
const crypto = require("node:crypto");
const { Prisma } = require("@prisma/client");

const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");

const {
  getKhaltiConfig
} = require("../config/khalti");

const PENDING = ["INITIATED", "PENDING"];

function toPaisa(amount) {
  const value = new Prisma.Decimal(amount).mul(100);

  if (
    !value.isInteger() ||
    value.lte(0) ||
    value.gt(Number.MAX_SAFE_INTEGER)
  ) {
    throw httpError(400, "Invalid payment amount");
  }

  return Number(value.toString());
}

async function khaltiRequest(endpoint, payload) {
  const config = getKhaltiConfig();

  let response;

  try {
    response = await fetch(
      `${config.apiBase}/${endpoint}`,
      {
        method: "POST",
        headers: {
          Authorization: `Key ${config.secretKey}`,
          "Content-Type": "application/json",
          Accept: "application/json"
        },
        body: JSON.stringify(payload),
        signal: AbortSignal.timeout(12000)
      }
    );
  } catch {
    throw httpError(
      502,
      "Khalti service could not be reached"
    );
  }

  let data;

  try {
    data = await response.json();
  } catch {
    throw httpError(
      502,
      "Invalid response from Khalti"
    );
  }

  return {
    ok: response.ok,
    httpStatus: response.status,
    data
  };
}

async function lockSeats(tx, reservations) {
  const ids = [
    ...new Set(reservations.map(r => r.seatId))
  ].sort();

  if (!ids.length) {
    throw httpError(409, "Booking has no seats");
  }

  await tx.$queryRaw(
    Prisma.sql`
      SELECT "id"
      FROM "Seat"
      WHERE "id" IN (${Prisma.join(ids)})
      ORDER BY "id"
      FOR UPDATE
    `
  );
}

// =========================================
// INITIATE DEPOSIT OR BALANCE
// =========================================

async function initiate(bookingId, userId, purpose) {
  const config = getKhaltiConfig();

  const prepared = await prisma.$transaction(
    async tx => {
      const snapshot = await tx.booking.findUnique({
        where: { id: bookingId },
        include: {
          reservations: {
            select: { seatId: true }
          }
        }
      });

      if (
        !snapshot ||
        snapshot.gamerId !== userId
      ) {
        throw httpError(404, "Booking not found");
      }

      await lockSeats(tx, snapshot.reservations);

      const booking = await tx.booking.findUnique({
        where: { id: bookingId }
      });

      let amount;

      if (purpose === "DEPOSIT") {
        if (
          booking.status !== "PENDING_DEPOSIT" ||
          !booking.holdExpiresAt ||
          booking.holdExpiresAt <= new Date() ||
          booking.startAt <= new Date() ||
          booking.mockDepositConfirmedAt
        ) {
          throw httpError(
            409,
            "Booking is not eligible for deposit"
          );
        }

        const count = await tx.seatReservation.count({
          where: {
            bookingId,
            active: true
          }
        });

        if (count !== snapshot.reservations.length) {
          throw httpError(
            409,
            "Booking seats have been released"
          );
        }

        amount = booking.depositAmount;
      } else if (purpose === "BALANCE") {
        if (booking.status !== "COMPLETED") {
          throw httpError(
            409,
            "Session must be completed first"
          );
        }

        const session = await tx.gamingSession.findUnique({
          where: { bookingId }
        });

        const depositPaid = await tx.payment.count({
          where: {
            bookingId,
            purpose: "DEPOSIT",
            status: "COMPLETED"
          }
        });

        if (
          !session ||
          session.status !== "COMPLETED" ||
          depositPaid !== 1
        ) {
          throw httpError(
            409,
            "Verified deposit and completed session required"
          );
        }

        amount = session.balanceDue;
      } else {
        throw httpError(400, "Invalid payment purpose");
      }

      if (
        !amount ||
        new Prisma.Decimal(amount).lte(0)
      ) {
        throw httpError(
          409,
          "There is no payment due"
        );
      }

      const completed = await tx.payment.findFirst({
        where: {
          bookingId,
          purpose,
          status: "COMPLETED"
        }
      });

      if (completed) {
        throw httpError(
          409,
          "Payment already completed"
        );
      }

      // Never initiate a new provider payment while
      // another provider's payment is unresolved.
      const unresolvedOther =
        await tx.payment.findFirst({
          where: {
            bookingId,
            purpose,
            provider: { not: "KHALTI" },
            status: {
              in: ["INITIATED", "PENDING", "REVIEW"]
            }
          }
        });

      if (unresolvedOther) {
        throw httpError(
          409,
          "Resolve the previous payment attempt first"
        );
      }

      const existing = await tx.payment.findFirst({
        where: {
          bookingId,
          purpose,
          provider: "KHALTI",
          status: {
            in: ["INITIATED", "PENDING", "REVIEW"]
          }
        },
        orderBy: {
          createdAt: "desc"
        }
      });

      if (existing) {
        if (existing.status === "REVIEW") {
          throw httpError(
            409,
            "Previous payment requires review"
          );
        }

        if (
          existing.khaltiPidx &&
          existing.khaltiPaymentUrl
        ) {
          return {
            payment: existing,
            reused: true
          };
        }

        throw httpError(
          409,
          "Previous payment initiation is unresolved"
        );
      }

      const payment = await tx.payment.create({
        data: {
          bookingId,
          purpose,
          provider: "KHALTI",
          status: "INITIATED",
          amount,
          currency: "NPR",
          transactionUuid:
            "KHALTI-" +
            crypto.randomBytes(16)
              .toString("hex")
              .toUpperCase(),
          checkoutToken:
            crypto.randomBytes(32)
              .toString("hex")
        }
      });

      // Extend the first deposit hold, but never
      // beyond the scheduled session start.
      if (purpose === "DEPOSIT") {
        const deadline = new Date(
          Math.min(
            booking.startAt.getTime(),
            Math.max(
              booking.holdExpiresAt.getTime(),
              Date.now() + 20 * 60000
            )
          )
        );

        await tx.booking.update({
          where: { id: bookingId },
          data: {
            holdExpiresAt: deadline
          }
        });
      }

      return {
        payment,
        reused: false
      };
    },
    {
      maxWait: 10000,
      timeout: 30000
    }
  );

  if (prepared.reused) {
    return prepared.payment;
  }

  const payment = prepared.payment;

  const request = {
    return_url:
      `${config.publicBaseUrl}/api/payments/khalti/return`,
    website_url: `${config.publicBaseUrl}/`,
    amount: toPaisa(payment.amount),
    purchase_order_id: payment.transactionUuid,
    purchase_order_name:
      `Playnex ${purpose} ${bookingId}`
  };

  const result = await khaltiRequest(
    "epayment/initiate/",
    request
  );

  if (!result.ok) {
    // A definite client-side rejection may be
    // retried later after correcting configuration.
    // Unknown server errors need manual review.
    await prisma.payment.update({
      where: { id: payment.id },
      data: {
        status:
          result.httpStatus >= 500
            ? "REVIEW"
            : "FAILED",
        gatewayStatus:
          `INITIATE_HTTP_${result.httpStatus}`
      }
    });

    throw httpError(
      502,
      `Khalti rejected payment initiation (HTTP ${result.httpStatus})`
    );
  }

  const data = result.data;

  let urlValid = false;

  try {
    const url = new URL(data.payment_url);
    urlValid =
      url.protocol === "https:" &&
      (
        url.hostname === "khalti.com" ||
        url.hostname.endsWith(".khalti.com")
      );
  } catch {
    urlValid = false;
  }

  if (
    typeof data.pidx !== "string" ||
    !data.pidx ||
    !urlValid
  ) {
    await prisma.payment.update({
      where: { id: payment.id },
      data: {
        status: "REVIEW",
        gatewayStatus: "INVALID_INITIATE_RESPONSE"
      }
    });

    throw httpError(
      502,
      "Invalid Khalti checkout response"
    );
  }

  const updated = await prisma.payment.update({
    where: { id: payment.id },
    data: {
      status: "PENDING",
      gatewayStatus: "Initiated",
      khaltiPidx: data.pidx,
      khaltiPaymentUrl: data.payment_url,
      khaltiExpiresAt:
        data.expires_at
          ? new Date(data.expires_at)
          : null
    }
  });

  return updated;
}

// =========================================
// VERIFY PAYMENT USING KHALTI LOOKUP
// =========================================

async function reconcile(paymentId) {
  const current = await prisma.payment.findUnique({
    where: { id: paymentId }
  });

  if (!current || current.provider !== "KHALTI") {
    throw httpError(404, "Khalti payment not found");
  }

  if (
    ["COMPLETED", "REVIEW"].includes(current.status)
  ) {
    return current;
  }

  if (!current.khaltiPidx) {
    throw httpError(
      409,
      "Khalti checkout was not initialized"
    );
  }

  const response = await khaltiRequest(
    "epayment/lookup/",
    { pidx: current.khaltiPidx }
  );

  const result = response.data;

  // Khalti can return HTTP 400 for expired
  // or cancelled payments. Inspect the body.
  if (
    !result ||
    typeof result.status !== "string" ||
    (
      !response.ok &&
      !["Expired", "User canceled"].includes(
        result.status
      )
    )
  ) {
    throw httpError(
      502,
      "Khalti lookup could not verify payment"
    );
  }

  const valid =
    result.pidx === current.khaltiPidx &&
    Number.isSafeInteger(Number(result.total_amount)) &&
    Number(result.total_amount) ===
      toPaisa(current.amount);

  if (!valid) {
    return prisma.payment.update({
      where: { id: current.id },
      data: {
        status: "REVIEW",
        gatewayStatus: "MISMATCH"
      }
    });
  }

  if (
    result.status === "Completed" &&
    result.refunded !== true
  ) {
    if (
      !result.transaction_id ||
      typeof result.transaction_id !== "string"
    ) {
      return prisma.payment.update({
        where: { id: current.id },
        data: {
          status: "REVIEW",
          gatewayStatus: "MISSING_TRANSACTION_ID"
        }
      });
    }

    return prisma.$transaction(async tx => {
      const snapshot = await tx.booking.findUnique({
        where: { id: current.bookingId },
        include: {
          reservations: {
            select: { seatId: true }
          }
        }
      });

      if (!snapshot) {
        throw httpError(404, "Booking not found");
      }

      await lockSeats(tx, snapshot.reservations);

      const payment = await tx.payment.findUnique({
        where: { id: current.id }
      });

      if (
        payment.status === "COMPLETED" ||
        payment.status === "REVIEW"
      ) {
        return payment;
      }

      const booking = await tx.booking.findUnique({
        where: { id: payment.bookingId }
      });

      const duplicate = await tx.payment.findFirst({
        where: {
          bookingId: payment.bookingId,
          purpose: payment.purpose,
          status: "COMPLETED",
          id: { not: payment.id }
        }
      });

      let canApply = !duplicate;

      if (payment.purpose === "DEPOSIT") {
        const activeCount =
          await tx.seatReservation.count({
            where: {
              bookingId: payment.bookingId,
              active: true
            }
          });

        canApply =
          canApply &&
          booking.status === "PENDING_DEPOSIT" &&
          !booking.mockDepositConfirmedAt &&
          booking.holdExpiresAt !== null &&
          booking.holdExpiresAt > new Date() &&
          booking.startAt > new Date() &&
          activeCount === snapshot.reservations.length;
      } else {
        const session =
          await tx.gamingSession.findUnique({
            where: { bookingId: payment.bookingId }
          });

        const paidDeposit = await tx.payment.count({
          where: {
            bookingId: payment.bookingId,
            purpose: "DEPOSIT",
            status: "COMPLETED"
          }
        });

        canApply =
          canApply &&
          booking.status === "COMPLETED" &&
          session?.status === "COMPLETED" &&
          paidDeposit === 1 &&
          session.balanceDue !== null &&
          new Prisma.Decimal(session.balanceDue)
            .equals(payment.amount);
      }

      if (!canApply) {
        return tx.payment.update({
          where: { id: payment.id },
          data: {
            status: "REVIEW",
            gatewayStatus: "Completed",
            gatewayRef: result.transaction_id,
            verifiedAt: new Date()
          }
        });
      }

      if (payment.purpose === "DEPOSIT") {
        const changed = await tx.booking.updateMany({
          where: {
            id: payment.bookingId,
            status: "PENDING_DEPOSIT",
            holdExpiresAt: {
              gt: new Date()
            }
          },
          data: {
            status: "CONFIRMED"
          }
        });

        if (changed.count !== 1) {
          return tx.payment.update({
            where: { id: payment.id },
            data: {
              status: "REVIEW",
              gatewayStatus: "Completed",
              gatewayRef: result.transaction_id,
              verifiedAt: new Date()
            }
          });
        }
      }

      return tx.payment.update({
        where: { id: payment.id },
        data: {
          status: "COMPLETED",
          gatewayStatus: "Completed",
          gatewayRef: result.transaction_id,
          verifiedAt: new Date()
        }
      });
    }, {
      maxWait: 10000,
      timeout: 30000
    });
  }

  let status = "PENDING";

  if (["Expired", "User canceled"].includes(
    result.status
  )) {
    status = "FAILED";
  } else if (
    !["Pending", "Initiated"].includes(
      result.status
    )
  ) {
    status = "REVIEW";
  }

  await prisma.payment.updateMany({
    where: {
      id: current.id,
      provider: "KHALTI",
      status: {
        in: ["INITIATED", "PENDING", "FAILED"]
      }
    },
    data: {
      status,
      gatewayStatus: result.status
    }
  });

  return prisma.payment.findUnique({
    where: { id: current.id }
  });
}

// ============================================
// AUTOMATIC KHALTI RECONCILIATION
// ============================================

async function reconcilePendingKhaltiPayments() {
  const cutoff = new Date(
    Date.now() - 5 * 60 * 1000
  );

  const payments = await prisma.payment.findMany({
    where: {
      provider: "KHALTI",

      status: {
        in: ["INITIATED", "PENDING"]
      },

      khaltiPidx: {
        not: null
      },

      createdAt: {
        lte: cutoff
      }
    },

    select: {
      id: true
    },

    orderBy: {
      createdAt: "asc"
    },

    take: 25
  });

  let completed = 0;

  for (const payment of payments) {
    try {
      const result = await reconcile(
        payment.id
      );

      if (result.status === "COMPLETED") {
        completed++;
      }
    } catch (error) {
      console.error(
        `[KHALTI] ${payment.id}:`,
        error.message
      );
    }
  }

  return completed;
}

module.exports = {
  initiate,
  reconcile,
  reconcilePendingKhaltiPayments
};
