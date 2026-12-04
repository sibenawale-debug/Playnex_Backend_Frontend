
const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");

async function createFeedback(userId, data) {
  const booking = await prisma.booking.findUnique({
    where: { id: data.bookingId },
    select: {
      id: true,
      gamerId: true,
      status: true
    }
  });

  if (!booking || booking.gamerId !== userId) {
    throw httpError(404, "Booking not found");
  }

  if (booking.status !== "COMPLETED") {
    throw httpError(
      409,
      "Feedback is allowed after a completed session"
    );
  }

  const existing = await prisma.feedback.findUnique({
    where: { bookingId: booking.id }
  });

  if (existing) {
    throw httpError(
      409,
      "Feedback already exists for this booking"
    );
  }

  return prisma.feedback.create({
    data: {
      userId,
      bookingId: booking.id,
      rating: data.rating,
      comment: data.comment || null
    }
  });
}

async function updateFeedback(id, userId, data) {
  const result = await prisma.feedback.updateMany({
    where: { id, userId },
    data: {
      ...(data.rating !== undefined
        ? { rating: data.rating }
        : {}),
      ...(data.comment !== undefined
        ? { comment: data.comment || null }
        : {}),
      // Edited feedback requires moderation again.
      isVisible: false
    }
  });

  if (result.count === 0) {
    throw httpError(404, "Feedback not found");
  }

  return prisma.feedback.findUnique({
    where: { id }
  });
}

async function getMyFeedback(userId) {
  return prisma.feedback.findMany({
    where: { userId },
    orderBy: { createdAt: "desc" },
    take: 100
  });
}

async function listFeedback(page = 1, limit = 10) {
  const where = { isVisible: true };

  const [items, total] = await prisma.$transaction([
    prisma.feedback.findMany({
      where,
      include: {
        user: {
          select: { name: true }
        }
      },
      orderBy: { createdAt: "desc" },
      skip: (page - 1) * limit,
      take: limit
    }),
    prisma.feedback.count({ where })
  ]);

  return {
    items,
    pagination: {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit)
    }
  };
}

async function getSummary() {
  const result = await prisma.feedback.aggregate({
    where: { isVisible: true },
    _avg: { rating: true },
    _count: { _all: true }
  });

  const distribution = await prisma.feedback.groupBy({
    by: ["rating"],
    where: { isVisible: true },
    _count: { _all: true },
    orderBy: { rating: "asc" }
  });

  return {
    averageRating: result._avg.rating || 0,
    totalReviews: result._count._all,
    distribution: distribution.map(item => ({
      rating: item.rating,
      count: item._count._all
    }))
  };
}

async function setVisibility(id, isVisible) {
  return prisma.feedback.update({
    where: { id },
    data: { isVisible }
  });
}

module.exports = {
  createFeedback,
  updateFeedback,
  getMyFeedback,
  listFeedback,
  getSummary,
  setVisibility
};
