
require("dotenv").config();

const prisma = require("../src/config/prisma");

const {
  processNoShows
} = require("../src/services/checkin.service");

async function main() {
  console.log("Checking Playnex no-shows...");

  const count = await processNoShows();

  console.log(
    `No-show cleanup completed. Processed ${count} booking(s).`
  );
}

main()
  .catch((error) => {
    console.error("No-show cleanup failed:", error);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
