
const crypto = require("node:crypto");
const QRCode = require("qrcode");
const { Prisma } = require("@prisma/client");

const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");

// Gamers can check in up to 15 minutes early.
const EARLY_CHECKIN_MINUTES = 15;
const QR_PREFIX = "PLAYNEX:CHECKIN:";

// --------------------------------------
// LOCK SEATS IN A CONSISTENT ORDER
// --------------------------------------
async function lockBookingSeats(tx, reservations) {
  const seatIds = [
    ...new Set(
      reservations.map((r) => r.seatId)
    )
  ].sort();

  if (seatIds.length === 0) {
    throw httpError(409, "Booking has no seats");
  }

  await tx.$queryRaw(
    Prisma.sql`
      SELECT "id"
      FROM "Seat"
      WHERE "id" IN (${Prisma.join(seatIds)})
      ORDER BY "id"
      FOR UPDATE
    `
  );
}

// --------------------------------------
// 1. GENERATE QR TICKET FOR GAMER
// --------------------------------------
async function getBookingQr(bookingId, actor) {
  const booking = await prisma.booking.findUnique({
    where: { id: bookingId }
  });

  if (!booking) {
    throw httpError(404, "Booking not found");
  }

  if (
    actor.role === "GAMER" &&
    booking.gamerId !== actor.id
  ) {
    throw httpError(404, "Booking not found");
  }

  if (booking.status !== "CONFIRMED") {
    throw httpError(
      409,
      "QR ticket is available only for confirmed bookings"
    );
  }

  const settings = await prisma.settings.findUnique({
    where: { id: 1 }
  });

  if (!settings) {
    throw httpError(500, "Settings not found");
  }

  const checkinDeadline = new Date(
    booking.startAt.getTime() +
    settings.checkInGraceMinutes * 60000
  );

  if (new Date() >= checkinDeadline) {
    throw httpError(
      409,
      "Check-in deadline has passed"
    );
  }

  let token = booking.qrToken;

  if (!token) {
    // Cryptographically random, hard-to-guess token.
    const proposedToken =
      crypto.randomBytes(32).toString("hex");

    // Conditional update handles concurrent QR requests.
    await prisma.booking.updateMany({
      where: {
        id: bookingId,
        status: "CONFIRMED",
        qrToken: null
      },
      data: {
        qrToken: proposedToken
      }
    });

    const latest = await prisma.booking.findUnique({
      where: { id: bookingId },
      select: {
        status: true,
        qrToken: true
      }
    });

    if (
      latest?.status !== "CONFIRMED" ||
      !latest.qrToken
    ) {
      throw httpError(
        409,
        "Booking is no longer confirmed"
      );
    }

    token = latest.qrToken;
  }

  const qrText = `${QR_PREFIX}${token}`;

  const qrDataUrl = await QRCode.toDataURL(qrText, {
    errorCorrectionLevel: "M",
    width: 280,
    margin: 2
  });

  return {
    bookingId: booking.id,
    qrText,
    qrDataUrl,
    startAt: booking.startAt,
    endAt: booking.endAt,
    checkinDeadline
  };
}

// --------------------------------------
// 2. VERIFY QR AND CHECK IN
// --------------------------------------
async function checkInWithQr(qrText) {
  if (
    typeof qrText !== "string" ||
    !qrText.startsWith(QR_PREFIX)
  ) {
    throw httpError(400, "Invalid QR code format");
  }

  const token = qrText.slice(QR_PREFIX.length);

  if (!/^[A-Za-z0-9_-]{10,128}$/.test(token)) {
    throw httpError(400, "Invalid QR code token");
  }

  return prisma.$transaction(
    async (tx) => {
      const snapshot = await tx.booking.findUnique({
        where: { qrToken: token },
        include: {
          reservations: {
            select: { seatId: true }
          }
        }
      });

      if (!snapshot) {
        throw httpError(404, "Invalid booking QR code");
      }

      await lockBookingSeats(
        tx,
        snapshot.reservations
      );

      // Always recheck booking state after seat locks.
      const booking = await tx.booking.findUnique({
        where: { id: snapshot.id }
      });

      if (booking.status !== "CONFIRMED") {
        throw httpError(
          409,
          `Booking cannot be checked in: ${booking.status}`
        );
      }

      const settings = await tx.settings.findUnique({
        where: { id: 1 }
      });

      if (!settings) {
        throw httpError(500, "Settings not found");
      }

      const now = new Date();

      const earliestCheckin = new Date(
        booking.startAt.getTime() -
        EARLY_CHECKIN_MINUTES * 60000
      );

      const checkinDeadline = new Date(
        booking.startAt.getTime() +
        settings.checkInGraceMinutes * 60000
      );

      if (now < earliestCheckin) {
        throw httpError(
          409,
          "Check-in is not open yet"
        );
      }

      if (now >= checkinDeadline) {
        throw httpError(
          409,
          "Check-in deadline has passed"
        );
      }

      const activeReservations =
        await tx.seatReservation.count({
          where: {
            bookingId: booking.id,
            active: true
          }
        });

      if (
        activeReservations !==
        snapshot.reservations.length
      ) {
        throw httpError(
          409,
          "Booking reservations are no longer active"
        );
      }

      const updated = await tx.booking.updateMany({
        where: {
          id: booking.id,
          status: "CONFIRMED",
          checkedInAt: null
        },
        data: {
          status: "CHECKED_IN",
          checkedInAt: now
        }
      });

      if (updated.count !== 1) {
        throw httpError(
          409,
          "Booking was already processed"
        );
      }

      return tx.booking.findUnique({
        where: { id: booking.id },
        select: {
          id: true,
          gamerId: true,
          status: true,
          startAt: true,
          endAt: true,
          checkedInAt: true,
          reservations: {
            select: {
              active: true,
              seat: {
                select: {
                  code: true,
                  type: true
                }
              }
            }
          }
        }
      });
    },
    {
      maxWait: 10000,
      timeout: 30000
    }
  );
}

// --------------------------------------
// 3. MARK A MISSED CHECK-IN
// --------------------------------------
async function markNoShow(
  bookingId,
  { strict = true } = {}
) {
  return prisma.$transaction(
    async (tx) => {
      const snapshot = await tx.booking.findUnique({
        where: { id: bookingId },
        include: {
          reservations: {
            select: { seatId: true }
          }
        }
      });

      if (!snapshot) {
        if (strict) {
          throw httpError(404, "Booking not found");
        }
        return null;
      }

      await lockBookingSeats(
        tx,
        snapshot.reservations
      );

      const booking = await tx.booking.findUnique({
        where: { id: bookingId }
      });

      if (
        booking.status !== "CONFIRMED" ||
        booking.checkedInAt !== null
      ) {
        if (strict) {
          throw httpError(
            409,
            "Only unchecked-in confirmed bookings can be marked no-show"
          );
        }
        return null;
      }

      const settings = await tx.settings.findUnique({
        where: { id: 1 }
      });

      if (!settings) {
        throw httpError(500, "Settings not found");
      }

      const now = new Date();
      const deadline = new Date(
        booking.startAt.getTime() +
        settings.checkInGraceMinutes * 60000
      );

      if (now < deadline) {
        if (strict) {
          throw httpError(
            409,
            "Check-in grace period has not ended"
          );
        }
        return null;
      }

      const updated = await tx.booking.updateMany({
        where: {
          id: bookingId,
          status: "CONFIRMED",
          checkedInAt: null
        },
        data: {
          status: "NO_SHOW",
          noShowMarkedAt: now,
          refundStatus: "FORFEITED",
          refundAmount: "0.00"
        }
      });

      if (updated.count !== 1) {
        if (strict) {
          throw httpError(
            409,
            "Booking state has changed"
          );
        }
        return null;
      }

      // Release all seats in the same transaction.
      await tx.seatReservation.updateMany({
        where: {
          bookingId,
          active: true
        },
        data: {
          active: false
        }
      });

      return tx.booking.findUnique({
        where: { id: bookingId },
        select: {
          id: true,
          status: true,
          noShowMarkedAt: true,
          refundStatus: true,
          refundAmount: true,
          reservations: {
            select: {
              active: true,
              seat: {
                select: { code: true }
              }
            }
          }
        }
      });
    },
    {
      maxWait: 10000,
      timeout: 30000
    }
  );
}

// --------------------------------------
// 4. AUTOMATIC NO-SHOW CLEANUP
// --------------------------------------
async function processNoShows() {
  const settings = await prisma.settings.findUnique({
    where: { id: 1 }
  });

  if (!settings) {
    throw httpError(500, "Settings not found");
  }

  const cutoff = new Date(
    Date.now() -
    settings.checkInGraceMinutes * 60000
  );

  const candidates = await prisma.booking.findMany({
    where: {
      status: "CONFIRMED",
      checkedInAt: null,
      startAt: {
        lte: cutoff
      }
    },
    select: {
      id: true
    },
    take: 100,
    orderBy: {
      startAt: "asc"
    }
  });

  let processed = 0;

  for (const candidate of candidates) {
    try {
      const updated = await markNoShow(
        candidate.id,
        { strict: false }
      );

      if (updated) {
        processed++;
        console.log(
          `[NO-SHOW] Booking ${candidate.id}`
        );
      }
    } catch (error) {
      // Other candidates should still be processed.
      console.error(
        `[NO-SHOW ERROR] ${candidate.id}:`,
        error.message
      );
    }
  }

  return processed;
}

module.exports = {
  getBookingQr,
  checkInWithQr,
  markNoShow,
  processNoShows
};
