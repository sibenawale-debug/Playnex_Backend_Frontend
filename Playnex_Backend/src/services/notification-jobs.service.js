
const prisma = require("../config/prisma");

// ============================================
// CREATE NOTIFICATION ONLY ONCE
// ============================================
async function emitNotification({
  userId,
  type,
  title,
  message,
  key
}) {
  return prisma.notification.upsert({
    where: {
      dedupeKey: key
    },
    update: {},
    create: {
      userId,
      type,
      title,
      message,
      dedupeKey: key
    }
  });
}

// ============================================
// AUTOMATIC REMINDERS
// ============================================
async function createReminders() {
  const now = new Date();

  const thirtyMinutesLater = new Date(
    now.getTime() + 30 * 60000
  );

  const tenMinutesLater = new Date(
    now.getTime() + 10 * 60000
  );

  let bookingReminders = 0;
  let sessionReminders = 0;
  let noShowAlerts = 0;

  // ------------------------------------------
  // 1. UPCOMING BOOKING REMINDERS
  // ------------------------------------------
  const bookings = await prisma.booking.findMany({
    where: {
      status: "CONFIRMED",
      startAt: {
        gt: now,
        lte: thirtyMinutesLater
      }
    },
    take: 100
  });

  for (const booking of bookings) {
    await emitNotification({
      userId: booking.gamerId,
      type: "BOOKING_REMINDER",
      title: "Upcoming Playnex booking",
      message:
        "Your gaming session starts within 30 minutes. " +
        "Please arrive with your QR ticket.",
      key: `booking-reminder:${booking.id}`
    });

    bookingReminders++;
  }

  // ------------------------------------------
  // 2. SESSION ENDING REMINDERS
  // ------------------------------------------
  const sessions =
    await prisma.gamingSession.findMany({
      where: {
        status: "RUNNING",
        booking: {
          endAt: {
            gt: now,
            lte: tenMinutesLater
          }
        }
      },
      include: {
        booking: true
      },
      take: 100
    });

  for (const session of sessions) {
    await emitNotification({
      userId: session.booking.gamerId,
      type: "SESSION_ENDING",
      title: "Gaming session ending soon",
      message:
        "Your gaming session ends within 10 minutes.",
      key: `session-ending:${session.id}`
    });

    sessionReminders++;
  }

  // ------------------------------------------
  // 3. NO-SHOW ALERTS
  // ------------------------------------------
  const oneDayAgo = new Date(
    now.getTime() - 24 * 60 * 60000
  );

  const noShows = await prisma.booking.findMany({
    where: {
      status: "NO_SHOW",
      noShowMarkedAt: {
        gte: oneDayAgo
      }
    },
    select: {
      id: true,
      gamerId: true
    },
    take: 100
  });

  for (const booking of noShows) {
    await emitNotification({
      userId: booking.gamerId,
      type: "NO_SHOW_ALERT",
      title: "Booking marked as no-show",
      message:
        "Your check-in deadline was missed. " +
        "The reserved seats have been released.",
      key: `no-show:${booking.id}`
    });

    noShowAlerts++;
  }

  return {
    bookingReminders,
    sessionReminders,
    noShowAlerts
  };
}

module.exports = {
  emitNotification,
  createReminders
};
