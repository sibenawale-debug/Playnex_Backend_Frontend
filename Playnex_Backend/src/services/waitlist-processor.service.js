
const { Prisma } = require("@prisma/client");

const prisma = require("../config/prisma");

// ============================================
// CHECK ONE WAITLIST ENTRY
// ============================================
async function checkWaitlistEntry(entryId) {
  return prisma.$transaction(
    async (tx) => {
      const snapshot = await tx.waitlistEntry.findUnique({
        where: { id: entryId }
      });

      if (!snapshot || snapshot.status !== "WAITING") {
        return false;
      }

      if (snapshot.startAt <= new Date()) {
        return false;
      }

      const seatIds = [...snapshot.seatIds].sort();

      if (seatIds.length === 0) {
        return false;
      }

      // Use the same seat lock order as booking creation.
      await tx.$queryRaw(
        Prisma.sql`
          SELECT "id"
          FROM "Seat"
          WHERE "id" IN (${Prisma.join(seatIds)})
          ORDER BY "id"
          FOR UPDATE
        `
      );

      // Recheck after acquiring the locks.
      const entry = await tx.waitlistEntry.findUnique({
        where: { id: entryId }
      });

      if (!entry || entry.status !== "WAITING") {
        return false;
      }

      if (entry.startAt <= new Date()) {
        return false;
      }

      const activeSeats = await tx.seat.count({
        where: {
          id: { in: seatIds },
          status: "ACTIVE"
        }
      });

      if (activeSeats !== seatIds.length) {
        return false;
      }

      const conflict =
        await tx.seatReservation.findFirst({
          where: {
            seatId: { in: seatIds },
            active: true,
            startAt: { lt: entry.endAt },
            endAt: { gt: entry.startAt }
          }
        });

      if (conflict) return false;

      const now = new Date();

      const updated = await tx.waitlistEntry.updateMany({
        where: {
          id: entry.id,
          status: "WAITING"
        },
        data: {
          status: "NOTIFIED",
          notifiedAt: now
        }
      });

      if (updated.count !== 1) {
        return false;
      }

      // The notification and waitlist status
      // are saved in the same transaction.
      await tx.notification.create({
        data: {
          userId: entry.userId,
          waitlistId: entry.id,
          type: "WAITLIST_AVAILABLE",
          title: "Gaming seats available!",
          message:
            "Your requested gaming seats are currently available. " +
            "Open Playnex to book them. Availability is not guaranteed."
        }
      });

      return true;
    },
    {
      maxWait: 10000,
      timeout: 30000
    }
  );
}

// ============================================
// AUTOMATIC WAITLIST PROCESSOR
// ============================================
async function processWaitlist() {
  const now = new Date();

  // Expire requests for sessions already starting
  // or in the past.
  await prisma.waitlistEntry.updateMany({
    where: {
      status: {
        in: ["WAITING", "NOTIFIED"]
      },
      startAt: {
        lte: now
      }
    },
    data: {
      status: "EXPIRED"
    }
  });

  const entries = await prisma.waitlistEntry.findMany({
    where: {
      status: "WAITING",
      startAt: {
        gt: now
      }
    },
    select: {
      id: true
    },
    orderBy: {
      createdAt: "asc"
    },
    take: 50
  });

  let notified = 0;

  for (const entry of entries) {
    try {
      const available =
        await checkWaitlistEntry(entry.id);

      if (available) {
        notified++;
        console.log(
          `[WAITLIST] Notified entry ${entry.id}`
        );
      }
    } catch (error) {
      console.error(
        `[WAITLIST ERROR] ${entry.id}:`,
        error.message
      );
    }
  }

  return notified;
}

module.exports = {
  processWaitlist
};
