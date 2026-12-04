
const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");

const {
  parseBookingWindow,
  assertOpeningHours
} = require("../utils/bookingTime");

// ============================================
// JOIN WAITLIST
// ============================================
async function joinWaitlist(userId, body) {
  const { start, end, durationMinutes } =
    parseBookingWindow(body);

  const settings = await prisma.settings.findUnique({
    where: { id: 1 }
  });

  if (!settings) {
    throw httpError(500, "Booking settings not found");
  }

  assertOpeningHours(start, durationMinutes, settings);

  const seatIds = [...new Set(body.seatIds)].sort();

  if (seatIds.length === 0 || seatIds.length > 18) {
    throw httpError(400, "Select between 1 and 18 seats");
  }

  const seats = await prisma.seat.findMany({
    where: {
      id: { in: seatIds }
    }
  });

  if (seats.length !== seatIds.length) {
    throw httpError(404, "One or more seats not found");
  }

  if (seats.some((seat) => seat.status !== "ACTIVE")) {
    throw httpError(
      409,
      "Waitlist is available only for active seats"
    );
  }

  // Check if any requested seat is currently booked.
  const conflictingReservation =
    await prisma.seatReservation.findFirst({
      where: {
        seatId: { in: seatIds },
        active: true,
        startAt: { lt: end },
        endAt: { gt: start }
      }
    });

  if (!conflictingReservation) {
    throw httpError(
      409,
      "These seats are currently available. Book them directly."
    );
  }

  // Prevent duplicate waiting requests.
  const duplicate = await prisma.waitlistEntry.findFirst({
    where: {
      userId,
      status: "WAITING",
      startAt: start,
      endAt: end,
      seatIds: {
        equals: seatIds
      }
    }
  });

  if (duplicate) {
    throw httpError(
      409,
      "You are already on the waitlist for these seats"
    );
  }

  const activeCount = await prisma.waitlistEntry.count({
    where: {
      userId,
      status: "WAITING"
    }
  });

  if (activeCount >= 20) {
    throw httpError(
      409,
      "Maximum of 20 active waitlist requests reached"
    );
  }

  return prisma.waitlistEntry.create({
    data: {
      userId,
      seatIds,
      startAt: start,
      endAt: end
    }
  });
}

// ============================================
// GET MY WAITLIST
// ============================================
async function getMyWaitlist(userId) {
  return prisma.waitlistEntry.findMany({
    where: { userId },
    orderBy: {
      createdAt: "desc"
    },
    take: 100
  });
}

// ============================================
// CANCEL WAITLIST REQUEST
// ============================================
async function cancelWaitlist(id, userId) {
  const updated = await prisma.waitlistEntry.updateMany({
    where: {
      id,
      userId,
      status: {
        in: ["WAITING", "NOTIFIED"]
      }
    },
    data: {
      status: "CANCELLED"
    }
  });

  if (updated.count === 0) {
    throw httpError(
      404,
      "Active waitlist request not found"
    );
  }

  return prisma.waitlistEntry.findUnique({
    where: { id }
  });
}

module.exports = {
  joinWaitlist,
  getMyWaitlist,
  cancelWaitlist
};
