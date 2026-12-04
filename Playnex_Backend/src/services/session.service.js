
const { Prisma } = require("@prisma/client");

const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");

const D = (value) => new Prisma.Decimal(value);
const ZERO = D(0);
const MINUTE_MS = 60 * 1000;

const sessionInclude = {
  booking: {
    select: {
      id: true,
      gamerId: true,
      status: true,
      startAt: true,
      endAt: true,
      totalAmount: true,
      depositAmount: true
    }
  },
  lines: {
    orderBy: { seatCode: "asc" }
  }
};

// ---------------------------------------
// Money allocation, without floating-point
// rounding errors.
// The last seat receives the remainder.
// ---------------------------------------
function allocateMoney(total, weights) {
  if (weights.length === 0) return [];

  let normalized = weights.map((w) => D(w));
  let weightSum = normalized.reduce(
    (sum, w) => sum.plus(w),
    ZERO
  );

  if (weightSum.lte(0)) {
    normalized = weights.map(() => D(1));
    weightSum = D(weights.length);
  }

  let allocated = ZERO;

  return normalized.map((weight, index) => {
    let amount;

    if (index === weights.length - 1) {
      amount = total.minus(allocated);
    } else {
      amount = total
        .mul(weight)
        .div(weightSum)
        .toDecimalPlaces(
          2,
          Prisma.Decimal.ROUND_DOWN
        );
    }

    allocated = allocated.plus(amount);
    return amount;
  });
}

// ---------------------------------------
// Row locks coordinate with booking,
// cancellation and check-in transactions.
// ---------------------------------------
async function lockSeats(tx, reservations) {
  const ids = [
    ...new Set(
      reservations.map((r) => r.seatId)
    )
  ].sort();

  if (ids.length === 0) {
    throw httpError(409, "Booking has no seats");
  }

  await tx.$queryRaw(
    Prisma.sql`
      SELECT "id"
      FROM "Seat"
      WHERE "id" IN (${Prisma.join(ids)})
      ORDER BY "id"
      FOR UPDATE
    `
  );
}

// ---------------------------------------
// Calculate billing from minutes used.
// The original booking price is the cap.
// ---------------------------------------
function calculateBill(
  totalBooked,
  deposit,
  bookedMinutes,
  billedMinutes,
  lines
) {
  const totalCharge = D(totalBooked)
    .mul(billedMinutes)
    .div(bookedMinutes)
    .toDecimalPlaces(
      2,
      Prisma.Decimal.ROUND_HALF_UP
    );

  const lineCharges = allocateMoney(
    totalCharge,
    lines.map((line) => line.bookedAmount)
  );

  const depositAmount = D(deposit);

  const depositApplied =
    depositAmount.lte(totalCharge)
      ? depositAmount
      : totalCharge;

  const balanceDue =
    totalCharge.minus(depositApplied);

  const creditAmount =
    depositAmount.minus(depositApplied);

  return {
    totalCharge,
    lineCharges,
    depositApplied,
    balanceDue,
    creditAmount
  };
}

// ---------------------------------------
// START SESSION
// CHECKED_IN -> IN_PROGRESS
// ---------------------------------------
async function startSession(bookingId) {
  return prisma.$transaction(
    async (tx) => {
      const snapshot = await tx.booking.findUnique({
        where: { id: bookingId },
        include: {
          reservations: {
            include: {
              seat: {
                select: {
                  id: true,
                  code: true,
                  type: true,
                  ratePerHour: true
                }
              }
            }
          }
        }
      });

      if (!snapshot) {
        throw httpError(404, "Booking not found");
      }

      await lockSeats(tx, snapshot.reservations);

      const booking = await tx.booking.findUnique({
        where: { id: bookingId }
      });

      if (
        booking.status !== "CHECKED_IN" ||
        !booking.checkedInAt
      ) {
        throw httpError(
          409,
          "Booking must be CHECKED_IN before starting"
        );
      }

      const now = new Date();

      if (now < booking.startAt) {
        throw httpError(
          409,
          "Gaming session cannot start before booking time"
        );
      }

      if (now >= booking.endAt) {
        throw httpError(
          409,
          "Reserved booking time has ended"
        );
      }

      const activeCount =
        await tx.seatReservation.count({
          where: {
            bookingId,
            active: true
          }
        });

      if (
        activeCount !== snapshot.reservations.length
      ) {
        throw httpError(
          409,
          "Some booking seats are no longer active"
        );
      }

      const existing =
        await tx.gamingSession.findUnique({
          where: { bookingId }
        });

      if (existing) {
        throw httpError(
          409,
          "A session already exists for this booking"
        );
      }

      const bookedMinutes = Math.round(
        (booking.endAt - booking.startAt) /
          MINUTE_MS
      );

      if (bookedMinutes <= 0) {
        throw httpError(
          409,
          "Invalid booking duration"
        );
      }

      // Allocate the locked booking quote across
      // seats using their base hourly rate weights.
      const rates = snapshot.reservations.map(
        (r) => r.seat.ratePerHour
      );

      const bookedAmounts = allocateMoney(
        D(booking.totalAmount),
        rates
      );

      const session = await tx.gamingSession.create({
        data: {
          bookingId,
          startedAt: now,
          bookedMinutes,
          lines: {
            create: snapshot.reservations.map(
              (r, i) => ({
                seatId: r.seatId,
                seatCode: r.seat.code,
                seatType: r.seat.type,
                baseRatePerHour: r.seat.ratePerHour,
                bookedAmount:
                  bookedAmounts[i].toFixed(2)
              })
            )
          }
        }
      });

      const updated = await tx.booking.updateMany({
        where: {
          id: bookingId,
          status: "CHECKED_IN"
        },
        data: {
          status: "IN_PROGRESS"
        }
      });

      if (updated.count !== 1) {
        throw httpError(
          409,
          "Booking status changed during session start"
        );
      }

      return tx.gamingSession.findUnique({
        where: { id: session.id },
        include: sessionInclude
      });
    },
    {
      maxWait: 10000,
      timeout: 30000
    }
  );
}

// ---------------------------------------
// STOP SESSION
// IN_PROGRESS -> COMPLETED
// automatic = true for cron cleanup
// ---------------------------------------
async function stopSession(
  bookingId,
  { automatic = false } = {}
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
        if (automatic) return null;
        throw httpError(404, "Booking not found");
      }

      await lockSeats(tx, snapshot.reservations);

      const booking = await tx.booking.findUnique({
        where: { id: bookingId }
      });

      const session =
        await tx.gamingSession.findUnique({
          where: { bookingId },
          include: {
            lines: {
              orderBy: { seatCode: "asc" }
            }
          }
        });

      if (
        !session ||
        session.status !== "RUNNING" ||
        booking.status !== "IN_PROGRESS"
      ) {
        if (automatic) return null;

        throw httpError(
          409,
          "No running session for this booking"
        );
      }

      const now = new Date();

      // Cron can only end sessions whose
      // reserved end time has been reached.
      if (automatic && now < booking.endAt) {
        return null;
      }

      // Never bill beyond the reserved end time.
      const endedAt =
        now < booking.endAt
          ? now
          : booking.endAt;

      const elapsedMs = Math.max(
        0,
        endedAt - session.startedAt
      );

      const billedMinutes = Math.min(
        session.bookedMinutes,
        Math.max(
          1,
          Math.ceil(elapsedMs / MINUTE_MS)
        )
      );

      const bill = calculateBill(
        booking.totalAmount,
        booking.depositAmount,
        session.bookedMinutes,
        billedMinutes,
        session.lines
      );

      const updated =
        await tx.gamingSession.updateMany({
          where: {
            id: session.id,
            status: "RUNNING"
          },
          data: {
            status: "COMPLETED",
            endedAt,
            billedMinutes,
            totalCharge:
              bill.totalCharge.toFixed(2),
            depositApplied:
              bill.depositApplied.toFixed(2),
            balanceDue:
              bill.balanceDue.toFixed(2),
            creditAmount:
              bill.creditAmount.toFixed(2)
          }
        });

      if (updated.count !== 1) {
        if (automatic) return null;

        throw httpError(
          409,
          "Session already completed"
        );
      }

      // Save the charge for every device.
      for (let i = 0; i < session.lines.length; i++) {
        await tx.gamingSessionLine.update({
          where: {
            id: session.lines[i].id
          },
          data: {
            charge:
              bill.lineCharges[i].toFixed(2)
          }
        });
      }

      await tx.booking.update({
        where: { id: bookingId },
        data: { status: "COMPLETED" }
      });

      // Once a session finishes, free the seats.
      await tx.seatReservation.updateMany({
        where: {
          bookingId,
          active: true
        },
        data: {
          active: false
        }
      });

      return tx.gamingSession.findUnique({
        where: { id: session.id },
        include: sessionInclude
      });
    },
    {
      maxWait: 10000,
      timeout: 30000
    }
  );
}

// ---------------------------------------
// GET SESSION TIMER + BILLING PREVIEW
// ---------------------------------------
async function getSession(bookingId, actor) {
  const session = await prisma.gamingSession.findUnique({
    where: { bookingId },
    include: sessionInclude
  });

  if (!session) {
    throw httpError(404, "Session not found");
  }

  if (
    actor.role === "GAMER" &&
    session.booking.gamerId !== actor.id
  ) {
    throw httpError(404, "Session not found");
  }

  const now = new Date();

  const effectiveNow =
    session.endedAt || now;

  const cappedNow =
    effectiveNow < session.booking.endAt
      ? effectiveNow
      : session.booking.endAt;

  const elapsedSeconds = Math.max(
    0,
    Math.floor(
      (cappedNow - session.startedAt) / 1000
    )
  );

  const remainingSeconds =
    session.status === "COMPLETED"
      ? 0
      : Math.max(
          0,
          Math.ceil(
            (session.booking.endAt - now) / 1000
          )
        );

  const previewMinutes = Math.min(
    session.bookedMinutes,
    Math.max(
      1,
      Math.ceil(elapsedSeconds / 60)
    )
  );

  const bill = calculateBill(
    session.booking.totalAmount,
    session.booking.depositAmount,
    session.bookedMinutes,
    session.billedMinutes || previewMinutes,
    session.lines
  );

  return {
    ...session,
    timer: {
      elapsedSeconds,
      remainingSeconds,
      billedMinutes:
        session.billedMinutes || previewMinutes,
      scheduledEndAt: session.booking.endAt,
      serverTime: now
    },
    billingPreview: {
      currency: "NPR",
      totalCharge: bill.totalCharge.toFixed(2),
      depositApplied:
        bill.depositApplied.toFixed(2),
      balanceDue: bill.balanceDue.toFixed(2),
      creditAmount:
        bill.creditAmount.toFixed(2)
    }
  };
}

// ---------------------------------------
// STAFF / OWNER: ALL ACTIVE SESSIONS
// ---------------------------------------
async function getActiveSessions() {
  return prisma.gamingSession.findMany({
    where: {
      status: "RUNNING"
    },
    include: sessionInclude,
    orderBy: {
      startedAt: "asc"
    },
    take: 100
  });
}

// ---------------------------------------
// CRON: CLOSE SESSIONS AT RESERVED END
// ---------------------------------------
async function closeDueSessions() {
  const sessions =
    await prisma.gamingSession.findMany({
      where: {
        status: "RUNNING",
        booking: {
          status: "IN_PROGRESS",
          endAt: {
            lte: new Date()
          }
        }
      },
      select: {
        bookingId: true
      },
      take: 100
    });

  let completed = 0;

  for (const session of sessions) {
    try {
      const result = await stopSession(
        session.bookingId,
        { automatic: true }
      );

      if (result) {
        completed++;
        console.log(
          `[SESSION] Auto-completed ${session.bookingId}`
        );
      }
    } catch (error) {
      console.error(
        `[SESSION ERROR] ${session.bookingId}:`,
        error.message
      );
    }
  }

  return completed;
}

module.exports = {
  startSession,
  stopSession,
  getSession,
  getActiveSessions,
  closeDueSessions
};
