
const { Prisma } = require("@prisma/client");

const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");

const { getQuote } = require(
  "./pricing.service"
);

const { assertOpeningHours } = require(
  "../utils/bookingTime"
);

const transactionOptions = {
  maxWait: 10000,
  timeout: 30000
};

async function extendSession(bookingId, minutes) {
  if (minutes !== 60) {
    throw httpError(
      400,
      "Session extension must be exactly 60 minutes"
    );
  }

  return prisma.$transaction(async (tx) => {
    // 1. Read original booking and reservations.
    const snapshot = await tx.booking.findUnique({
      where: { id: bookingId },
      include: {
        reservations: {
          select: {
            id: true,
            seatId: true
          }
        }
      }
    });

    if (!snapshot) {
      throw httpError(404, "Booking not found");
    }

    const seatIds = [
      ...new Set(
        snapshot.reservations.map(r => r.seatId)
      )
    ].sort();

    if (seatIds.length === 0) {
      throw httpError(
        409,
        "Booking does not contain seats"
      );
    }

    // 2. Lock seats in the same order used
    //    by the booking and session services.
    await tx.$queryRaw(
      Prisma.sql`
        SELECT "id"
        FROM "Seat"
        WHERE "id" IN (${Prisma.join(seatIds)})
        ORDER BY "id"
        FOR UPDATE
      `
    );

    // 3. Re-read booking and running session.
    const booking = await tx.booking.findUnique({
      where: { id: bookingId }
    });

    const session = await tx.gamingSession.findUnique({
      where: { bookingId },
      include: {
        lines: true
      }
    });

    if (
      booking.status !== "IN_PROGRESS" ||
      session?.status !== "RUNNING"
    ) {
      throw httpError(
        409,
        "Only a running gaming session can be extended"
      );
    }

    const now = new Date();

    if (now >= booking.endAt) {
      throw httpError(
        409,
        "The reserved session time has ended"
      );
    }

    // 4. Maximum total booking time: 8 hours.
    const existingMinutes = Math.round(
      (
        booking.endAt.getTime() -
        booking.startAt.getTime()
      ) / 60000
    );

    if (existingMinutes + minutes > 480) {
      throw httpError(
        409,
        "Booking duration cannot exceed 8 hours"
      );
    }

    const newEndAt = new Date(
      booking.endAt.getTime() +
      minutes * 60000
    );

    // 5. Check gaming-zone opening hours.
    const settings = await tx.settings.findUnique({
      where: { id: 1 }
    });

    if (!settings) {
      throw httpError(
        500,
        "Booking settings not found"
      );
    }

    assertOpeningHours(
      booking.startAt,
      existingMinutes + minutes,
      settings
    );

    // 6. Confirm all original reservations
    //    are still active.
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
        "One or more session seats were released"
      );
    }

    // 7. Check for another overlapping booking
    //    or tournament in the extension period.
    const conflict =
      await tx.seatReservation.findFirst({
        where: {
          id: {
            notIn: snapshot.reservations.map(
              r => r.id
            )
          },
          seatId: { in: seatIds },
          active: true,
          startAt: { lt: newEndAt },
          endAt: { gt: booking.endAt }
        }
      });

    if (conflict) {
      throw httpError(
        409,
        "Another reservation overlaps the extension"
      );
    }

    // 8. Calculate the additional charge using
    //    the existing Playnex pricing service.
    const quote = await getQuote({
      seatIds,
      startAt: booking.endAt.toISOString(),
      endAt: newEndAt.toISOString()
    }, tx);

    const extraCharge = new Prisma.Decimal(
      String(quote.total)
    );

    if (
      !Array.isArray(quote.lines) ||
      quote.lines.length !== seatIds.length
    ) {
      throw httpError(
        500,
        "Invalid extension pricing breakdown"
      );
    }

    // 9. Extend original reservations.
    //    PostgreSQL exclusion constraint protects
    //    against overlapping active reservations.
    await tx.seatReservation.updateMany({
      where: {
        bookingId,
        active: true
      },
      data: {
        endAt: newEndAt
      }
    });

    // 10. Update booking price and end time.
    await tx.booking.update({
      where: { id: bookingId },
      data: {
        endAt: newEndAt,
        totalAmount: {
          increment: extraCharge
        }
      }
    });

    // 11. Update the gaming session timer.
    await tx.gamingSession.update({
      where: { bookingId },
      data: {
        bookedMinutes: {
          increment: minutes
        }
      }
    });

    // 12. Add the extension charges to the
    //     existing device billing lines.
    for (const line of quote.lines) {
      const updated =
        await tx.gamingSessionLine.updateMany({
          where: {
            sessionId: session.id,
            seatId: line.seatId
          },
          data: {
            bookedAmount: {
              increment: new Prisma.Decimal(
                String(line.amount)
              )
            }
          }
        });

      if (updated.count !== 1) {
        throw httpError(
          500,
          "Session billing line was not found"
        );
      }
    }

    return {
      bookingId,
      addedMinutes: minutes,
      newEndAt,
      extensionCharge: extraCharge.toFixed(2),
      currency: "NPR"
    };
  }, transactionOptions);
}

module.exports = {
  extendSession
};
