
const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");

// ============================================
// GET USER NOTIFICATIONS
// ============================================
async function getNotifications(userId, query = {}) {
  const page = Math.max(1, Number(query.page || 1));
  const limit = Math.min(
    50,
    Math.max(1, Number(query.limit || 10))
  );

  const where = {
    userId
  };

  if (query.unread === "true") {
    where.readAt = null;
  }

  const [notifications, total, unreadCount] =
    await prisma.$transaction([
      prisma.notification.findMany({
        where,
        orderBy: {
          createdAt: "desc"
        },
        skip: (page - 1) * limit,
        take: limit
      }),

      prisma.notification.count({ where }),

      prisma.notification.count({
        where: {
          userId,
          readAt: null
        }
      })
    ]);

  return {
    notifications,
    unreadCount,
    pagination: {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit)
    }
  };
}

// ============================================
// MARK NOTIFICATION AS READ
// ============================================
async function markAsRead(notificationId, userId) {
  const result = await prisma.notification.updateMany({
    where: {
      id: notificationId,
      userId
    },
    data: {
      readAt: new Date()
    }
  });

  if (result.count === 0) {
    throw httpError(404, "Notification not found");
  }

  return prisma.notification.findUnique({
    where: {
      id: notificationId
    }
  });
}

// ============================================
// MARK ALL USER NOTIFICATIONS AS READ
// ============================================
async function markAllAsRead(userId) {
  const result = await prisma.notification.updateMany({
    where: {
      userId,
      readAt: null
    },
    data: {
      readAt: new Date()
    }
  });

  return result.count;
}

module.exports = {
  getNotifications,
  markAsRead,
  markAllAsRead
};
