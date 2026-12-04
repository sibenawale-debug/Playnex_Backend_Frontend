
const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");

// ==========================================
// REPORT DATE RANGE
// ==========================================
function getRange(query = {}) {
  const to = query.to
    ? new Date(query.to)
    : new Date();

  const from = query.from
    ? new Date(query.from)
    : new Date(to.getTime() - 30 * 86400000);

  if (
    !Number.isFinite(from.getTime()) ||
    !Number.isFinite(to.getTime()) ||
    from >= to
  ) {
    throw httpError(400, "Invalid report date range");
  }

  if (to - from > 90 * 86400000) {
    throw httpError(
      400,
      "Report period cannot exceed 90 days"
    );
  }

  return { from, to };
}

function dateFilter(field, range) {
  return {
    [field]: {
      gte: range.from,
      lt: range.to
    }
  };
}

// ==========================================
// DASHBOARD SUMMARY
// ==========================================
async function getDashboard(query) {
  const range = getRange(query);

  const [
    bookingGroups,
    revenueGroups,
    sessionStats,
    newGamers,
    waitlistCount,
    tournamentCount,
    pendingRefunds,
    outstandingRows
  ] = await Promise.all([
    prisma.booking.groupBy({
      by: ["status"],
      where: dateFilter("createdAt", range),
      _count: { _all: true }
    }),

    prisma.payment.groupBy({
      by: ["purpose"],
      where: {
        status: "COMPLETED",
        ...dateFilter("verifiedAt", range)
      },
      _sum: { amount: true },
      _count: { _all: true }
    }),

    prisma.gamingSession.aggregate({
      where: {
        status: "COMPLETED",
        ...dateFilter("endedAt", range)
      },
      _count: { _all: true },
      _sum: {
        billedMinutes: true,
        totalCharge: true
      }
    }),

    prisma.user.count({
      where: {
        role: "GAMER",
        ...dateFilter("createdAt", range)
      }
    }),

    prisma.waitlistEntry.count({
      where: { status: "WAITING" }
    }),

    prisma.tournament.count({
      where: {
        status: { in: ["OPEN", "CLOSED"] }
      }
    }),

    prisma.booking.aggregate({
      where: { refundStatus: "REFUND_PENDING" },
      _sum: { refundAmount: true },
      _count: { _all: true }
    }),

    prisma.$queryRaw`
      SELECT
        COALESCE(SUM(gs."balanceDue"), 0) AS "total"
      FROM "GamingSession" gs
      WHERE gs."status" = 'COMPLETED'
        AND gs."endedAt" >= ${range.from}
        AND gs."endedAt" < ${range.to}
        AND NOT EXISTS (
          SELECT 1
          FROM "Payment" p
          WHERE p."bookingId" = gs."bookingId"
            AND p."purpose" = 'BALANCE'
            AND p."status" = 'COMPLETED'
        )
    `
  ]);

  const bookings = {};

  for (const group of bookingGroups) {
    bookings[group.status] = group._count._all;
  }

  const revenue = {
    deposit: "0.00",
    balance: "0.00",
    total: "0.00",
    transactionCount: 0
  };

  let totalRevenue = 0;

  for (const group of revenueGroups) {
    const amount = Number(group._sum.amount || 0);

    if (group.purpose === "DEPOSIT") {
      revenue.deposit = amount.toFixed(2);
    } else {
      revenue.balance = amount.toFixed(2);
    }

    totalRevenue += amount;
    revenue.transactionCount += group._count._all;
  }

  revenue.total = totalRevenue.toFixed(2);

  return {
    period: {
      from: range.from,
      to: range.to
    },
    bookings,
    revenue: {
      currency: "NPR",
      ...revenue
    },
    sessions: {
      completed: sessionStats._count._all,
      billedMinutes: sessionStats._sum.billedMinutes || 0,
      calculatedCharges:
        String(sessionStats._sum.totalCharge || 0)
    },
    newGamers,
    waitingRequests: waitlistCount,
    activeTournaments: tournamentCount,
    pendingRefunds: {
      count: pendingRefunds._count._all,
      amount: String(
        pendingRefunds._sum.refundAmount || 0
      )
    },
    outstandingSessionBalances:
      String(outstandingRows[0]?.total || 0)
  };
}

// ==========================================
// VERIFIED eSEWA DAILY REVENUE
// ==========================================
async function getDailyRevenue(query) {
  const range = getRange(query);

  const rows = await prisma.$queryRaw`
    SELECT
      TO_CHAR(
        p."verifiedAt" AT TIME ZONE 'Asia/Kathmandu',
        'YYYY-MM-DD'
      ) AS "day",

      COALESCE(
        SUM(CASE
          WHEN p."purpose" = 'DEPOSIT'
          THEN p."amount"
          ELSE 0
        END), 0
      ) AS "deposit",

      COALESCE(
        SUM(CASE
          WHEN p."purpose" = 'BALANCE'
          THEN p."amount"
          ELSE 0
        END), 0
      ) AS "balance",

      COALESCE(SUM(p."amount"), 0) AS "total",

      COUNT(*)::int AS "transactions"

    FROM "Payment" p
    WHERE p."status" = 'COMPLETED'
      AND p."verifiedAt" >= ${range.from}
      AND p."verifiedAt" < ${range.to}

    GROUP BY 1
    ORDER BY 1 ASC
  `;

  return {
    currency: "NPR",
    timezone: "Asia/Kathmandu",
    from: range.from,
    to: range.to,
    rows: rows.map(row => ({
      day: row.day,
      deposit: String(row.deposit),
      balance: String(row.balance),
      total: String(row.total),
      transactions: row.transactions
    }))
  };
}

// ==========================================
// GAMING DEVICE USAGE
// ==========================================
async function getDeviceUsage(query) {
  const range = getRange(query);

  const rows = await prisma.$queryRaw`
    SELECT
      gl."seatId",
      gl."seatCode",
      gl."seatType"::text AS "seatType",

      COUNT(*)::int AS "sessions",

      COALESCE(
        SUM(gs."billedMinutes"), 0
      )::int AS "billedMinutes",

      COALESCE(
        SUM(gl."charge"), 0
      ) AS "calculatedCharges"

    FROM "GamingSessionLine" gl

    JOIN "GamingSession" gs
      ON gs."id" = gl."sessionId"

    WHERE gs."status" = 'COMPLETED'
      AND gs."endedAt" >= ${range.from}
      AND gs."endedAt" < ${range.to}

    GROUP BY
      gl."seatId",
      gl."seatCode",
      gl."seatType"

    ORDER BY "billedMinutes" DESC
    LIMIT 100
  `;

  return {
    period: range,
    devices: rows.map(row => ({
      ...row,
      calculatedCharges:
        String(row.calculatedCharges)
    }))
  };
}

module.exports = {
  getDashboard,
  getDailyRevenue,
  getDeviceUsage
};
