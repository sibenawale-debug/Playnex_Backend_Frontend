
require("dotenv").config();

const prisma = require("../src/config/prisma");

const BASE_URL = "http://localhost:8080";

// ======================================
// 1. HTTP HELPER
// ======================================

async function request(method, path, token, body) {
  const response = await fetch(BASE_URL + path, {
    method,
    headers: {
      "Content-Type": "application/json",
      ...(token
        ? { Authorization: `Bearer ${token}` }
        : {})
    },
    ...(body
      ? { body: JSON.stringify(body) }
      : {})
  });

  return {
    status: response.status,
    data: await response.json()
  };
}

// ======================================
// 2. LOGIN
// ======================================

async function login(email, password) {
  if (!email || !password) {
    throw new Error("Missing test credentials in .env");
  }

  const result = await request(
    "POST",
    "/api/auth/login",
    null,
    { email, password }
  );

  if (result.status !== 200) {
    throw new Error(
      `Login failed (${result.status}): ${result.data.message}`
    );
  }

  return {
    id: result.data.data.user.id,
    token: result.data.data.token
  };
}

// ======================================
// 3. GENERATE FUTURE BOOKING TIMES
// ======================================

function getFutureSlot(daysAhead) {
  const future = new Date(
    Date.now() + daysAhead * 86400000
  );

  const parts = new Intl.DateTimeFormat(
    "en-US",
    {
      timeZone: "Asia/Kathmandu",
      year: "numeric",
      month: "2-digit",
      day: "2-digit"
    }
  ).formatToParts(future);

  const get = (type) =>
    Number(
      parts.find((p) => p.type === type).value
    );

  // Nepal time: UTC + 05:45
  const start = Date.UTC(
    get("year"),
    get("month") - 1,
    get("day"),
    12,
    0
  ) - 345 * 60000;

  return {
    startAt: new Date(start).toISOString(),
    endAt: new Date(start + 3600000).toISOString()
  };
}

// ======================================
// 4. FIND AN AVAILABLE SEAT AND SLOT
// ======================================

async function findAvailableSlot(token) {
  for (let day = 2; day <= 30; day++) {
    const slot = getFutureSlot(day);

    const params = new URLSearchParams(slot);

    const result = await request(
      "GET",
      `/api/availability?${params.toString()}`,
      token
    );

    if (result.status !== 200) {
      throw new Error(
        `Availability failed: ${result.data.message}`
      );
    }

    const seat = result.data.data.seats.find(
      (s) =>
        s.type === "PC" &&
        s.status === "ACTIVE" &&
        s.availability === "available"
    );

    if (seat) {
      return { seat, slot };
    }
  }

  throw new Error(
    "No available future test slot found"
  );
}

// ======================================
// 5. RUN CONCURRENCY TEST
// ======================================

async function main() {
  console.log("Starting concurrency test...");

  // Login as two separate gamers
  const gamerA = await login(
    process.env.TEST_GAMER_A_EMAIL,
    process.env.TEST_GAMER_A_PASSWORD
  );

  const gamerB = await login(
    process.env.TEST_GAMER_B_EMAIL,
    process.env.TEST_GAMER_B_PASSWORD
  );

  if (gamerA.id === gamerB.id) {
    throw new Error(
      "Use two different gamer accounts"
    );
  }

  console.log("Both gamers logged in successfully.");

  // Select a free PC and future time slot
  const { seat, slot } = await findAvailableSlot(
    gamerA.token
  );

  console.log("Testing seat:", seat.code);
  console.log("Start:", slot.startAt);
  console.log("End:", slot.endAt);

  // Both gamers request the SAME seat
  const bookingBody = {
    seatIds: [seat.id],
    startAt: slot.startAt,
    endAt: slot.endAt
  };

  console.log("Sending parallel booking requests...");

  // Send both requests simultaneously
  const [resultA, resultB] = await Promise.all([
    request(
      "POST",
      "/api/bookings",
      gamerA.token,
      bookingBody
    ),
    request(
      "POST",
      "/api/bookings",
      gamerB.token,
      bookingBody
    )
  ]);

  console.log("Gamer A:", resultA.status);
  console.log("Gamer B:", resultB.status);

  console.log(
    "Gamer A message:",
    resultA.data.message
  );

  console.log(
    "Gamer B message:",
    resultB.data.message
  );

  // ====================================
  // 6. VERIFY DATABASE RECORDS
  // ====================================

  const count = await prisma.seatReservation.count({
    where: {
      seatId: seat.id,
      active: true,
      startAt: {
        lt: new Date(slot.endAt)
      },
      endAt: {
        gt: new Date(slot.startAt)
      }
    }
  });

  console.log("Active overlapping reservations:", count);

  // Exactly one successful request
  const statuses = [
    resultA.status,
    resultB.status
  ].sort((a, b) => a - b);

  if (
    statuses[0] === 201 &&
    statuses[1] === 409 &&
    count === 1
  ) {
    console.log("\n==========================");
    console.log("CONCURRENCY TEST PASSED");
    console.log("==========================");

    console.log(
      "Only one gamer successfully reserved the seat."
    );

  } else {
    console.error("\nCONCURRENCY TEST FAILED");
    console.error("Expected: 201 and 409");
    console.error("Actual:", statuses);
    console.error("Database reservation count:", count);

    process.exitCode = 1;
  }
}

// ======================================
// EXECUTE
// ======================================

main()
  .catch((error) => {
    console.error("Test error:", error.message);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
