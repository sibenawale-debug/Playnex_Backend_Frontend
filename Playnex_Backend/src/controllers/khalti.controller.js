
const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");

const service = require(
  "../services/khalti-payment.service"
);

const asyncHandler = require(
  "../utils/asyncHandler"
);

function paymentResponse(payment) {
  return {
    paymentId: payment.id,
    bookingId: payment.bookingId,
    provider: "KHALTI",
    purpose: payment.purpose,
    amount: payment.amount,
    currency: payment.currency,
    status: payment.status,
    gatewayStatus: payment.gatewayStatus,
    pidx: payment.khaltiPidx,
    paymentUrl: payment.khaltiPaymentUrl,
    verifiedAt: payment.verifiedAt
  };
}

exports.initiateDeposit = asyncHandler(
  async (req, res) => {
    const payment = await service.initiate(
      req.params.bookingId,
      req.user.id,
      "DEPOSIT"
    );

    res.status(201).json({
      status: "success",
      data: {
        payment: paymentResponse(payment)
      },
      message: "Khalti deposit checkout created"
    });
  }
);

exports.initiateBalance = asyncHandler(
  async (req, res) => {
    const payment = await service.initiate(
      req.params.bookingId,
      req.user.id,
      "BALANCE"
    );

    res.status(201).json({
      status: "success",
      data: {
        payment: paymentResponse(payment)
      },
      message: "Khalti balance checkout created"
    });
  }
);

exports.getStatus = asyncHandler(
  async (req, res) => {
    const payment = await prisma.payment.findUnique({
      where: { id: req.params.id },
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
      payment.provider !== "KHALTI" ||
      (
        payment.booking.gamerId !== req.user.id &&
        !["STAFF", "OWNER"].includes(req.user.role)
      )
    ) {
      throw httpError(404, "Payment not found");
    }

    const checked = await service.reconcile(payment.id);

    const booking = await prisma.booking.findUnique({
      where: { id: payment.bookingId },
      select: { status: true }
    });

    res.status(200).json({
      status: "success",
      data: {
        payment: paymentResponse(checked),
        bookingStatus: booking?.status
      },
      message: "Khalti payment status fetched"
    });
  }
);

// Browser return page.
// Browser query parameters are never proof of payment.
exports.callback = asyncHandler(
  async (req, res) => {
    const pidx = req.query.pidx;

    if (
      typeof pidx !== "string" ||
      pidx.length < 3 ||
      pidx.length > 200
    ) {
      throw httpError(400, "Invalid Khalti callback");
    }

    const payment = await prisma.payment.findUnique({
      where: { khaltiPidx: pidx }
    });

    if (!payment || payment.provider !== "KHALTI") {
      throw httpError(404, "Payment not found");
    }

    const verified = await service.reconcile(payment.id);

    const completed = verified.status === "COMPLETED";

    const message = completed
      ? "Payment verified by Khalti."
      : "Payment is not yet confirmed. Check Playnex payment status.";

    res.status(200).type("html").send(`
      <!doctype html>
      <html lang="en">
      <head>
        <meta charset="utf-8">
        <meta name="viewport"
              content="width=device-width, initial-scale=1">
        <title>Playnex Payment</title>
      </head>
      <body style="font-family:Arial,sans-serif;
                   max-width:560px;
                   margin:60px auto;
                   padding:20px">
        <h2>Playnex — Khalti Payment</h2>
        <p>${message}</p>
        <p>Open Playnex to check your booking.</p>
      </body>
      </html>
    `);
  }
);
