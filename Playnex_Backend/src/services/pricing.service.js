
const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");

const {
  MINUTE,
  minutesFromHHMM,
  getLocalMinutes
} = require("../utils/time");

// =====================================
// 1. GET ALL PRICING RULES
// =====================================
const getRules = async () => {
  return prisma.pricingRule.findMany({
    orderBy: [
      { seatType: "asc" },
      { startTime: "asc" }
    ]
  });
};

// =====================================
// 2. CHECK PRICING RULE CONFLICTS
// =====================================
const checkRuleConflict = async (data, ignoreId) => {
  if (!data.isActive) return;

  if (!data.startTime || !data.endTime) {
    throw httpError(400, "Pricing hours are required");
  }

  if (data.startTime >= data.endTime) {
    throw httpError(400, "End time must be after start time");
  }

  const existing = await prisma.pricingRule.findMany({
    where: {
      seatType: data.seatType,
      minDurationMinutes: data.minDurationMinutes,
      isActive: true,
      ...(ignoreId ? { id: { not: ignoreId } } : {})
    }
  });

  const conflict = existing.some((rule) => {
    return (
      rule.startTime < data.endTime &&
      data.startTime < rule.endTime
    );
  });

  if (conflict) {
    throw httpError(
      409,
      "An active pricing rule already covers this time range"
    );
  }
};

// =====================================
// 3. CREATE PRICING RULE
// =====================================
const createRule = async (data) => {
  const rule = {
    minDurationMinutes: 60,
    isActive: true,
    isPeak: false,
    ...data
  };

  await checkRuleConflict(rule);

  return prisma.pricingRule.create({
    data: rule
  });
};

// =====================================
// 4. UPDATE PRICING RULE
// =====================================
const updateRule = async (id, data) => {
  const existing = await prisma.pricingRule.findUnique({
    where: { id }
  });

  if (!existing) {
    throw httpError(404, "Pricing rule not found");
  }

  const merged = { ...existing, ...data };

  await checkRuleConflict(merged, id);

  return prisma.pricingRule.update({
    where: { id },
    data
  });
};

// =====================================
// 5. DISABLE PRICING RULE
// =====================================
const disableRule = async (id) => {
  const existing = await prisma.pricingRule.findUnique({
    where: { id }
  });

  if (!existing) {
    throw httpError(404, "Pricing rule not found");
  }

  return prisma.pricingRule.update({
    where: { id },
    data: { isActive: false }
  });
};

// =====================================
// 6. CALCULATE BOOKING PRICE
// DAY 6: SUPPORT PRISMA TRANSACTIONS
// =====================================
const getQuote = async (
  { seatIds, startAt, endAt },
  db = prisma
) => {
  const start = new Date(startAt);
  const end = new Date(endAt);

  // Validate dates
  if (
    Number.isNaN(start.getTime()) ||
    Number.isNaN(end.getTime())
  ) {
    throw httpError(400, "Invalid booking date");
  }

  const durationMinutes =
    (end.getTime() - start.getTime()) / MINUTE;

  // Validate duration
  if (
    !Number.isInteger(durationMinutes) ||
    durationMinutes < 60 ||
    durationMinutes > 480 ||
    start.getTime() % MINUTE !== 0 ||
    end.getTime() % MINUTE !== 0
  ) {
    throw httpError(
      400,
      "Duration must be 60 to 480 whole minutes"
    );
  }

  // Check duplicate seat IDs
  const uniqueSeatIds = [...new Set(seatIds)];

  if (uniqueSeatIds.length !== seatIds.length) {
    throw httpError(
      400,
      "Duplicate seats are not allowed"
    );
  }

  // =====================================
  // UPDATED QUERY 1: FETCH SEATS
  // =====================================
  const seats = await db.seat.findMany({
    where: {
      id: { in: uniqueSeatIds }
    }
  });

  if (seats.length !== uniqueSeatIds.length) {
    throw httpError(
      404,
      "One or more seats were not found"
    );
  }

  // Check maintenance / inactive devices
  if (seats.some((seat) => seat.status !== "ACTIVE")) {
    throw httpError(
      409,
      "One or more seats are unavailable for booking"
    );
  }

  // =====================================
  // UPDATED QUERY 2: FETCH SETTINGS
  // =====================================
  const settings = await db.settings.findUnique({
    where: { id: 1 }
  });

  if (!settings) {
    throw httpError(
      500,
      "Booking settings are missing"
    );
  }

  // =====================================
  // UPDATED QUERY 3: FETCH PRICING RULES
  // =====================================
  const rules = await db.pricingRule.findMany({
    where: {
      isActive: true
    }
  });

  const opening = minutesFromHHMM(
    settings.openingTime
  );

  const closing = minutesFromHHMM(
    settings.closingTime
  );

  const lines = [];

  // =====================================
  // CALCULATE EACH SEAT'S PRICE
  // =====================================
  for (const seat of seats) {
    let amount = 0;
    const appliedRates = new Set();

    for (
      let minute = 0;
      minute < durationMinutes;
      minute++
    ) {
      const instant = new Date(
        start.getTime() + minute * MINUTE
      );

      const localMinutes = getLocalMinutes(
        instant,
        settings.timezone
      );

      // Validate opening hours
      if (
        localMinutes < opening ||
        localMinutes >= closing
      ) {
        throw httpError(
          400,
          "Booking is outside opening hours"
        );
      }

      // Find matching pricing rules
      const matching = rules
        .filter((rule) => {
          return (
            rule.seatType === seat.type &&
            durationMinutes >= rule.minDurationMinutes &&
            localMinutes >= minutesFromHHMM(
              rule.startTime
            ) &&
            localMinutes < minutesFromHHMM(
              rule.endTime
            )
          );
        })
        .sort(
          (a, b) =>
            b.minDurationMinutes -
            a.minDurationMinutes
        );

      if (matching.length === 0) {
        throw httpError(
          400,
          `No pricing rule for ${seat.code} at this time`
        );
      }

      // Prevent conflicting pricing rules
      if (
        matching.length > 1 &&
        matching[0].minDurationMinutes ===
          matching[1].minDurationMinutes
      ) {
        throw httpError(
          409,
          `Overlapping pricing rules for ${seat.code}`
        );
      }

      const rate = Number(
        matching[0].ratePerHour
      );

      amount += rate / 60;
      appliedRates.add(rate);
    }

    lines.push({
      seatId: seat.id,
      code: seat.code,
      type: seat.type,
      durationMinutes,
      appliedRatesPerHour: [...appliedRates],
      amount: Number(amount.toFixed(2))
    });
  }

  // =====================================
  // CALCULATE TOTAL PRICE
  // =====================================
  const total = Number(
    lines
      .reduce(
        (sum, line) => sum + line.amount,
        0
      )
      .toFixed(2)
  );

  // =====================================
  // CALCULATE REQUIRED DEPOSIT
  // =====================================
  const depositAmount = Number(
    (
      Number(settings.depositPerSeat) *
      seats.length
    ).toFixed(2)
  );

  // =====================================
  // RETURN BOOKING QUOTE
  // =====================================
  return {
    currency: "NPR",
    startAt: start.toISOString(),
    endAt: end.toISOString(),
    durationMinutes,
    lines,
    total,
    depositAmount
  };
};

// =====================================
// EXPORT SERVICES
// =====================================
module.exports = {
  getRules,
  createRule,
  updateRule,
  disableRule,
  getQuote
};
