
const { randomBytes } = require("crypto");
const { Prisma } = require("@prisma/client");

const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");
const pricingService = require("./pricing.service");

const {
  parseBookingWindow,
  assertOpeningHours
} = require("../utils/bookingTime");

// =============================================
// RELEASE EXPIRED HOLDS FOR SELECTED SEATS
// =============================================
const releaseExpiredHolds = async (tx, seatIds) => {
  const expiredBookings = await tx.booking.findMany({
    where: {
      status: "PENDING_DEPOSIT",
      holdExpiresAt: { lte: new Date() },
      reservations: {
        some: {
          seatId: { in: seatIds },
          active: true
        }
      }
    },
    select: { id: true }
  });

  if (expiredBookings.length === 0) return;

  const ids = expiredBookings.map((booking) => booking.id);

  await tx.booking.updateMany({
    where: {
      id: { in: ids },
      status: "PENDING_DEPOSIT"
    },
    data: { status: "EXPIRED" }
  });

  await tx.seatReservation.updateMany({
    where: {
      bookingId: { in: ids },
      active: true
    },
    data: { active: false }
  });
};

// =============================================
// CREATE SINGLE / SQUAD BOOKING
// =============================================
const createBooking = async (gamerId, input) => {
  const { seatIds, startAt, endAt } = input;

  const { start, end, durationMinutes } =
    parseBookingWindow({ startAt, endAt });

  const ids = [...new Set(seatIds)].sort();

  if (ids.length !== seatIds.length) {
    throw httpError(400, "Duplicate seat IDs are not allowed");
  }

  if (ids.length === 0 || ids.length > 18) {
    throw httpError(400, "Choose between 1 and 18 seats");
  }

  try {
    const result = await prisma.$transaction(
      async (tx) => {

        // 1. Lock selected seat rows.
        // Parameters are safely bound by Prisma.
        const lockedSeats = await tx.$queryRaw(
          Prisma.sql`
            SELECT "id"
            FROM "Seat"
            WHERE "id" IN (${Prisma.join(ids)})
            ORDER BY "id"
            FOR UPDATE
          `
        );

        if (lockedSeats.length !== ids.length) {
          throw httpError(
            404,
            "One or more selected seats were not found"
          );
        }

        // 2. Release expired deposit holds
        await releaseExpiredHolds(tx, ids);

        // 3. Read settings within the transaction
        const settings = await tx.settings.findUnique({
          where: { id: 1 }
        });

        if (!settings) {
          throw httpError(500, "Booking settings not found");
        }

        assertOpeningHours(
          start,
          durationMinutes,
          settings
        );

        // 4. Calculate price in this transaction
        // This also verifies device status.
        const quote = await pricingService.getQuote(
          { seatIds: ids, startAt, endAt },
          tx
        );

        // 5. Check overlapping reservations
        const conflict = await tx.seatReservation.findFirst({
          where: {
            seatId: { in: ids },
            active: true,
            startAt: { lt: end },
            endAt: { gt: start }
          },
          include: {
            seat: {
              select: { code: true }
            }
          }
        });

        if (conflict) {
          throw httpError(
            409,
            `${conflict.seat.code} is no longer free. Nothing was booked.`
          );
        }

        // 6. Set deposit payment deadline
        const holdExpiresAt = new Date(
          Date.now() + settings.holdMinutes * 60000
        );

        const pxRef =
          `PX-${Date.now()}-${randomBytes(4)
            .toString("hex")
            .toUpperCase()}`;

        // 7. Create one booking
        const booking = await tx.booking.create({
          data: {
            gamerId,
            startAt: start,
            endAt: end,
            status: "PENDING_DEPOSIT",
            totalAmount: quote.total.toFixed(2),
            depositAmount:
              quote.depositAmount.toFixed(2),
            holdExpiresAt,
            pxRef
          }
        });

        // 8. Create every seat reservation
        await tx.seatReservation.createMany({
          data: ids.map((seatId) => ({
            seatId,
            bookingId: booking.id,
            startAt: start,
            endAt: end,
            active: true
          }))
        });

        // 9. Return booking with seat details
        const savedBooking = await tx.booking.findUnique({
          where: { id: booking.id },
          include: {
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
          }
        });

        return {
          booking: savedBooking,
          quote
        };
      },
      {
        maxWait: 10000,
        timeout: 30000
      }
    );

    return result;

  } catch (error) {

    // Preserve intentional HTTP errors
    if (error.statusCode) {
      throw error;
    }

    const details =
      `${error.message || ""} ${JSON.stringify(error.meta || {})}`;

    // PostgreSQL exclusion constraint / transaction conflict
    if (
      details.includes("SeatReservation_no_overlap") ||
      details.includes("23P01") ||
      error.code === "P2004" ||
      error.code === "P2034"
    ) {
      throw httpError(
        409,
        "One or more seats were just booked. Nothing was booked."
      );
    }

    // Unexpected errors go to the error middleware
    throw error;
  }
};

// =============================================
// GET LOGGED-IN GAMER'S BOOKINGS
// =============================================
const getMyBookings = async (gamerId) => {
  return prisma.booking.findMany({
    where: { gamerId },
    orderBy: { createdAt: "desc" },
    include: {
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
    }
  });
};

module.exports = {
  createBooking,
  getMyBookings
};
