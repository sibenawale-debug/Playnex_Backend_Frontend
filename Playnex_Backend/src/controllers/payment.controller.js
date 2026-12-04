
const prisma = require("../config/prisma");

const httpError = require("../utils/httpError");

const asyncHandler = require(
  "../utils/asyncHandler"
);

const khaltiService = require(
  "../services/khalti-payment.service"
);

// ============================================
// ACCESS CONTROL
// ============================================

function canAccess(payment, user) {
  return (
    payment.booking.gamerId === user.id ||
    ["STAFF", "OWNER"].includes(user.role)
  );
}

// ============================================
// PAYMENT HISTORY
// ============================================

exports.myPayments = asyncHandler(
  async (req, res) => {
    const payments = await prisma.payment.findMany({
      where: {
        booking: {
          gamerId: req.user.id
        }
      },

      select: {
        id: true,
        bookingId: true,
        provider: true,
        purpose: true,
        amount: true,
        currency: true,
        status: true,
        gatewayStatus: true,
        gatewayRef: true,
        verifiedAt: true,
        createdAt: true
      },

      orderBy: {
        createdAt: "desc"
      },

      take: 100
    });

    res.status(200).json({
      status: "success",
      data: { payments },
      message: "Payment history fetched"
    });
  }
);

// ============================================
// PAYMENT STATUS
// ============================================

exports.getStatus = asyncHandler(
  async (req, res) => {
    const payment = await prisma.payment.findUnique({
      where: {
        id: req.params.id
      },

      include: {
        booking: {
          select: {
            gamerId: true,
            status: true
          }
        }
      }
    });

    if (
      !payment ||
      !canAccess(payment, req.user)
    ) {
      throw httpError(
        404,
        "Payment not found"
      );
    }

    let result = payment;

    // Only Khalti receives new gateway lookups.
    // Historical payments remain readable,
    // without initiating old gateway requests.
    if (payment.provider === "KHALTI") {
      result = await khaltiService.reconcile(
        payment.id
      );
    }

    const booking = await prisma.booking.findUnique({
      where: {
        id: payment.bookingId
      },
      select: {
        status: true
      }
    });

    res.status(200).json({
      status: "success",

      data: {
        payment: {
          id: result.id,
          bookingId: result.bookingId,
          provider: result.provider,
          purpose: result.purpose,
          amount: result.amount,
          currency: result.currency,
          status: result.status,
          gatewayStatus: result.gatewayStatus,
          gatewayRef: result.gatewayRef,
          verifiedAt: result.verifiedAt
        },

        bookingStatus: booking?.status
      },

      message: "Payment status fetched"
    });
  }
);

// ============================================
// VERIFIED PAYMENT RECEIPT
// ============================================

exports.receipt = asyncHandler(
  async (req, res) => {
    const payment = await prisma.payment.findUnique({
      where: {
        id: req.params.id
      },

      include: {
        booking: {
          select: {
            id: true,
            gamerId: true,
            startAt: true,
            endAt: true,
            pxRef: true
          }
        }
      }
    });

    if (
      !payment ||
      !canAccess(payment, req.user)
    ) {
      throw httpError(
        404,
        "Payment not found"
      );
    }

    if (payment.status !== "COMPLETED") {
      throw httpError(
        409,
        "Verified payment receipt is not available"
      );
    }

    res.status(200).json({
      status: "success",

      data: {
        receipt: {
          paymentId: payment.id,
          bookingId: payment.bookingId,
          bookingReference: payment.booking.pxRef,

          provider: payment.provider,
          purpose: payment.purpose,
          amount: payment.amount,
          currency: payment.currency,

          gatewayReference: payment.gatewayRef,
          transactionReference:
            payment.transactionUuid,

          verifiedAt: payment.verifiedAt,

          bookingStartAt: payment.booking.startAt,
          bookingEndAt: payment.booking.endAt
        }
      },

      message: "Verified payment receipt fetched"
    });
  }
);

// ============================================
// STAFF / OWNER PAYMENT REVIEW
// ============================================

exports.reviewPayments = asyncHandler(
  async (req, res) => {
    const payments = await prisma.payment.findMany({
      where: {
        status: "REVIEW"
      },

      select: {
        id: true,
        bookingId: true,
        provider: true,
        purpose: true,
        amount: true,
        currency: true,
        status: true,
        gatewayStatus: true,
        gatewayRef: true,
        createdAt: true,

        booking: {
          select: {
            id: true,
            status: true,
            gamerId: true
          }
        }
      },

      orderBy: {
        createdAt: "desc"
      },

      take: 100
    });

    res.status(200).json({
      status: "success",

      data: {
        payments,
        count: payments.length
      },

      message: "Payments requiring review fetched"
    });
  }
);
