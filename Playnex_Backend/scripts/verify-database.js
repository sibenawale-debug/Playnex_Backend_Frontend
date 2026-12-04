
require("dotenv").config();

const prisma = require("../src/config/prisma");

const requiredTables = [
  "User",
  "Seat",
  "PricingRule",
  "Settings",
  "Booking",
  "SeatReservation",
  "GamingSession",
  "GamingSessionLine",
  "WaitlistEntry",
  "Notification",
  "DeviceToken",
  "Payment",
  "Feedback",
  "Tournament",
  "TournamentEntry"
];

async function verifyTables() {
  console.log("\n1. Checking database tables");

  const rows = await prisma.$queryRaw`
    SELECT tablename AS "name"
    FROM pg_tables
    WHERE schemaname = 'public'
  `;

  const existing = new Set(
    rows.map(row => row.name)
  );

  let failures = 0;

  for (const table of requiredTables) {
    if (existing.has(table)) {
      console.log(`[OK] ${table}`);
    } else {
      console.error(`[MISSING] ${table}`);
      failures++;
    }
  }

  return failures;
}

async function verifyOverlapConstraint() {
  console.log(
    "\n2. Checking seat overlap protection"
  );

  const constraints = await prisma.$queryRaw`
    SELECT
      c.conname AS "name",
      pg_get_constraintdef(c.oid) AS "definition"
    FROM pg_constraint c
    WHERE c.contype = 'x'
      AND c.conrelid =
        to_regclass('public."SeatReservation"')
  `;

  const found = constraints.some(row => {
    const definition = row.definition;

    return (
      definition.includes("EXCLUDE") &&
      definition.includes("seatId") &&
      definition.includes("&&")
    );
  });

  if (!found) {
    console.error(
      "[MISSING] Seat overlap exclusion constraint"
    );
    return 1;
  }

  console.log(
    "[OK] PostgreSQL exclusion constraint exists"
  );

  for (const constraint of constraints) {
    console.log(`Name: ${constraint.name}`);
    console.log(constraint.definition);
  }

  return 0;
}

async function verifySettings() {
  console.log("\n3. Checking Playnex settings");

  const settings = await prisma.settings.findUnique({
    where: { id: 1 }
  });

  if (!settings) {
    console.error(
      "[MISSING] Default settings record"
    );
    return 1;
  }

  console.log("[OK] Settings record exists");
  console.log(
    `Timezone: ${settings.timezone}`
  );
  console.log(
    `Deposit per seat: ${settings.depositPerSeat}`
  );
  console.log(
    `Hold duration: ${settings.holdMinutes} minutes`
  );

  return 0;
}

async function verifyReleasedReservations() {
  console.log(
    "\n4. Checking completed and cancelled reservations"
  );

  const rows = await prisma.$queryRaw`
    SELECT
      b."id",
      b."status"::text AS "status",
      COUNT(sr."id")::int AS "activeCount"
    FROM "Booking" b
    JOIN "SeatReservation" sr
      ON sr."bookingId" = b."id"
    WHERE b."status" IN (
      'CANCELLED',
      'EXPIRED',
      'NO_SHOW',
      'COMPLETED'
    )
      AND sr."active" = true
    GROUP BY b."id", b."status"
    LIMIT 20
  `;

  if (rows.length === 0) {
    console.log(
      "[OK] No released bookings retain active reservations"
    );
    return 0;
  }

  console.error(
    "[WARNING] Some finalized bookings still block seats"
  );

  for (const row of rows) {
    console.error(
      `${row.id}: ${row.status}, active=${row.activeCount}`
    );
  }

  return rows.length;
}

async function verifyPaymentDuplicates() {
  console.log(
    "\n5. Checking completed eSewa payments"
  );

  const groups = await prisma.payment.groupBy({
    by: ["bookingId", "purpose"],
    where: {
      status: "COMPLETED"
    },
    _count: {
      _all: true
    }
  });

  const duplicates = groups.filter(
    group => group._count._all > 1
  );

  if (duplicates.length === 0) {
    console.log(
      "[OK] No duplicate completed payment purposes"
    );
    return 0;
  }

  for (const payment of duplicates) {
    console.error(
      `[DUPLICATE] Booking ${payment.bookingId}, ` +
      `purpose ${payment.purpose}`
    );
  }

  return duplicates.length;
}

async function main() {
  console.log("==================================");
  console.log("PLAYNEX DATABASE VERIFICATION");
  console.log("==================================");

  const database = await prisma.$queryRaw`
    SELECT
      current_database() AS "database",
      current_schema() AS "schema"
  `;

  console.log(
    `Database: ${database[0].database}`
  );

  console.log(
    `Schema: ${database[0].schema}`
  );

  let failures = 0;

  failures += await verifyTables();

  if (failures === 0) {
    failures += await verifyOverlapConstraint();
    failures += await verifySettings();
    failures += await verifyReleasedReservations();
    failures += await verifyPaymentDuplicates();
  } else {
    console.log(
      "\nSkipping further checks because tables are missing"
    );
  }

  console.log("\n==================================");
  console.log(`Verification problems: ${failures}`);
  console.log("==================================");

  if (failures > 0) {
    process.exitCode = 1;
  } else {
    console.log(
      "Database structure checks passed"
    );
  }
}

main()
  .catch(error => {
    console.error(
      "Verification failed:",
      error.message
    );

    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
