
const { Prisma } = require("@prisma/client");
const prisma = require("../config/prisma");

// Automatically expire unpaid bookings
const expirePendingHolds = async () => {

  // Find bookings whose payment deadline has passed
  const expiredBookings = await prisma.booking.findMany({
    where: {
      status: "PENDING_DEPOSIT",
      holdExpiresAt: {
        lte: new Date()
      }
    },
    select: {
      id: true
    },
    take: 100,
    orderBy: {
      holdExpiresAt: "asc"
    }
  });

  let expiredCount = 0;

  for (const booking of expiredBookings) {
    // Update the booking and release its seats
    // within one database transaction.
    const expired = await prisma.$transaction(
      async (tx) => {

        const current = await tx.booking.findUnique({
          where: { id: booking.id },
          include: {
            reservations: {
              select: { seatId: true }
            }
          }
        });

        if (!current) return false;

        // Lock associated seats in a stable order.
        const seatIds = [
          ...new Set(
            current.reservations.map(r => r.seatId)
          )
        ].sort();

        if (seatIds.length > 0) {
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

        // Recheck after acquiring locks.
        const result = await tx.booking.updateMany({
          where: {
            id: booking.id,
            status: "PENDING_DEPOSIT",
            holdExpiresAt: {
              lte: new Date()
            }
          },
          data: {
            status: "EXPIRED"
          }
        });

        if (result.count === 0) return false;

        // Release all seats for this booking.
        await tx.seatReservation.updateMany({
          where: {
            bookingId: booking.id,
            active: true
          },
          data: {
            active: false
          }
        });

        return true;
      },
      {
        maxWait: 10000,
        timeout: 30000
      }
    );

    if (expired) {
      expiredCount++;
      console.log(`Booking expired: ${booking.id}`);
    }
  }

  return expiredCount;
};

module.exports = {
  expirePendingHolds
};
