
require("dotenv").config();

const prisma = require("../src/config/prisma");

const {
  expirePendingHolds
} = require("../src/services/hold.service");

async function main() {
  console.log("Checking expired Playnex bookings...");

  const count = await expirePendingHolds();

  console.log(
    `Cleanup completed. Expired ${count} booking(s).`
  );
}

main()
  .catch((error) => {
    console.error("Cleanup failed:", error);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
