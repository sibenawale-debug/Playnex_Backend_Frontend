
const { Prisma } = require("@prisma/client");

const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");

const bookingDetails = {
  gamer: {
    select: {
      id: true,
      name: true,
      email: true
    }
  },
  reservations: {
    include: {
      seat: {
        select: {
          id: true,
          code: true,
          type: true
        }
      }
    }
  }
};

async function lockSeats(tx, reservations) {
  const ids = [
    ...new Set(reservations.map(r => r.seatId))
  ].sort();

  if (!ids.length) {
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

// Removed: confirmMockDeposit
// Real deposit verification is handled by
// esewa-payment.service.js.

// ==========================================
// CANCEL BOOKING
// ==========================================
async function cancelBooking(bookingId, actor) {
  return prisma.$transaction(async tx => {
    const snapshot = await tx.booking.findUnique({
      where: { id: bookingId },
      include: {
        reservations: {
          select: { seatId: true }
        }
      }
    });

    if (!snapshot) {
      throw httpError(404, "Booking not found");
    }

    if (
      actor.role === "GAMER" &&
      snapshot.gamerId !== actor.id
    ) {
      throw httpError(404, "Booking not found");
    }

    if (
      !["GAMER", "STAFF", "OWNER"].includes(
        actor.role
      )
    ) {
      throw httpError(403, "Access denied");
    }

    await lockSeats(tx, snapshot.reservations);

    const booking = await tx.booking.findUnique({
      where: { id: bookingId }
    });

    if (
      !["PENDING_DEPOSIT", "CONFIRMED"].includes(
        booking.status
      )
    ) {
      throw httpError(
        409,
        `Cannot cancel a ${booking.status} booking`
      );
    }

    const settings = await tx.settings.findUnique({
      where: { id: 1 }
    });

    if (!settings) {
      throw httpError(500, "Booking settings missing");
    }

    const now = new Date();

    const checkInDeadline = new Date(
      booking.startAt.getTime() +
      settings.checkInGraceMinutes * 60000
    );

    if (now >= checkInDeadline) {
      throw httpError(
        409,
        "Check-in deadline has passed"
      );
    }

    if (
      booking.status === "PENDING_DEPOSIT" &&
      booking.holdExpiresAt &&
      booking.holdExpiresAt <= now
    ) {
      throw httpError(
        409,
        "Unpaid booking hold has expired"
      );
    }

    const minutesBeforeStart =
      (booking.startAt.getTime() -
        now.getTime()) / 60000;

    const refundable =
      minutesBeforeStart >=
      settings.refundCutoffMinutes;

    const paidDeposit = await tx.payment.findFirst({
      where: {
        bookingId,
        purpose: "DEPOSIT",
        status: "COMPLETED"
      },
      select: { id: true }
    });

    let refundStatus = "NONE";
    let refundAmount = "0.00";

    if (booking.status === "CONFIRMED") {
      if (paidDeposit) {
        if (refundable) {
          refundStatus = "REFUND_PENDING";
          refundAmount =
            booking.depositAmount.toFixed(2);
        } else {
          refundStatus = "FORFEITED";
        }
      } else if (booking.mockDepositConfirmedAt) {
        if (refundable) {
          refundStatus = "MOCK_REFUNDED";
          refundAmount =
            booking.depositAmount.toFixed(2);
        } else {
          refundStatus = "FORFEITED";
        }
      }
    }

    const updated = await tx.booking.updateMany({
      where: {
        id: bookingId,
        status: booking.status
      },
      data: {
        status: "CANCELLED",
        cancelledAt: now,
        refundStatus,
        refundAmount
      }
    });

    if (updated.count !== 1) {
      throw httpError(
        409,
        "Booking state changed during cancellation"
      );
    }

    await tx.seatReservation.updateMany({
      where: {
        bookingId,
        active: true
      },
      data: { active: false }
    });

    return tx.booking.findUnique({
      where: { id: bookingId },
      include: bookingDetails
    });
  }, {
    maxWait: 10000,
    timeout: 30000
  });
}

// ==========================================
// PAGINATED BOOKING HISTORY
// ==========================================
async function listBookings({
  actor,
  ownOnly = false,
  filters = {}
}) {
  const page = Number(filters.page || 1);
  const limit = Number(filters.limit || 10);

  const where = {};

  if (ownOnly) {
    where.gamerId = actor.id;
  } else {
    if (!["OWNER", "STAFF"].includes(actor.role)) {
      throw httpError(403, "Access denied");
    }

    if (filters.gamerId) {
      where.gamerId = filters.gamerId;
    }
  }

  if (filters.status) {
    where.status = filters.status;
  }

  if (filters.from || filters.to) {
    where.startAt = {};

    if (filters.from) {
      where.startAt.gte = new Date(filters.from);
    }

    if (filters.to) {
      where.startAt.lte = new Date(filters.to);
    }
  }

  const [total, bookings] = await prisma.$transaction([
    prisma.booking.count({ where }),
    prisma.booking.findMany({
      where,
      include: bookingDetails,
      orderBy: { createdAt: "desc" },
      skip: (page - 1) * limit,
      take: limit
    })
  ]);

  return {
    bookings,
    pagination: {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit)
    }
  };
}

module.exports = {
  cancelBooking,
  listBookings
};
