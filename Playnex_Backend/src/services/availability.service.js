
const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");

const {
  parseBookingWindow,
  assertOpeningHours
} = require("../utils/bookingTime");

const getAvailability = async (query, gamerId) => {
  const { start, end, durationMinutes } =
    parseBookingWindow(query);

  const settings = await prisma.settings.findUnique({
    where: { id: 1 }
  });

  if (!settings) {
    throw httpError(500, "Booking settings not found");
  }

  assertOpeningHours(start, durationMinutes, settings);

  const seats = await prisma.seat.findMany({
    orderBy: { code: "asc" }
  });

  const reservations = await prisma.seatReservation.findMany({
    where: {
      active: true,
      startAt: { lt: end },
      endAt: { gt: start }
    },
    include: {
      booking: {
        select: {
          gamerId: true,
          status: true,
          holdExpiresAt: true
        }
      }
    }
  });

  const now = new Date();
  const reservationMap = new Map();

  for (const reservation of reservations) {
    const booking = reservation.booking;

    // Ignore expired payment holds in the display.
    // Booking creation also releases these from the DB.
    if (
      booking?.status === "PENDING_DEPOSIT" &&
      booking.holdExpiresAt &&
      booking.holdExpiresAt <= now
    ) {
      continue;
    }

    reservationMap.set(
      reservation.seatId,
      reservation
    );
  }

  const result = seats.map((seat) => {
    let availability = "available";

    if (seat.status !== "ACTIVE") {
      availability = "maintenance";
    } else {
      const reservation = reservationMap.get(seat.id);

      if (reservation) {
        const booking = reservation.booking;

        if (booking && booking.gamerId === gamerId) {
          availability = "yours";
        } else if (!booking) {
          availability = "reserved";
        } else if (booking.status === "PENDING_DEPOSIT") {
          availability = "held";
        } else if (
          ["CHECKED_IN", "IN_PROGRESS"].includes(
            booking.status
          )
        ) {
          availability = "occupied";
        } else {
          availability = "reserved";
        }
      }
    }

    return {
      id: seat.id,
      code: seat.code,
      type: seat.type,
      status: seat.status,
      ratePerHour: seat.ratePerHour,
      availability
    };
  });

  return {
    startAt: start.toISOString(),
    endAt: end.toISOString(),
    seats: result
  };
};

module.exports = { getAvailability };
