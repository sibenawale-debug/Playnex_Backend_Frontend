
require("dotenv").config();

const { PrismaClient } = require("@prisma/client");
const bcrypt = require("bcryptjs");

const prisma = new PrismaClient();

async function main() {
  console.log("Starting Playnex database seeding...");

  // 1. Create test users
  const users = [
    {
      name: "Playnex Owner",
      email: "owner@playnex.test",
      role: "OWNER",
      password: process.env.SEED_OWNER_PASSWORD
    },
    {
      name: "Playnex Staff",
      email: "staff@playnex.test",
      role: "STAFF",
      password: process.env.SEED_STAFF_PASSWORD
    },
    {
      name: "Test Gamer",
      email: "gamer@playnex.test",
      role: "GAMER",
      password: process.env.SEED_GAMER_PASSWORD
    }
  ];

  for (const user of users) {
    if (!user.password || user.password.length < 12) {
      throw new Error(
        `Missing or short seed password for ${user.role}`
      );
    }

    const passwordHash = await bcrypt.hash(
      user.password,
      12
    );

    await prisma.user.upsert({
      where: { email: user.email },
      update: {},
      create: {
        name: user.name,
        email: user.email,
        role: user.role,
        passwordHash
      }
    });
  }

  console.log("3 test users created.");

  // 2. Create 16 gaming PCs
  for (let i = 1; i <= 16; i++) {
    const code = `PC-${String(i).padStart(2, "0")}`;

    await prisma.seat.upsert({
      where: { code },
      update: {},
      create: {
        code,
        type: "PC",
        status: "ACTIVE",
        ratePerHour: "150.00",
        description: `Gaming PC ${i}`
      }
    });
  }

  console.log("16 gaming PCs created.");

  // 3. Create 2 PS5 consoles
  for (let i = 1; i <= 2; i++) {
    const code = `PS5-${String(i).padStart(2, "0")}`;

    await prisma.seat.upsert({
      where: { code },
      update: {},
      create: {
        code,
        type: "PS5",
        status: "ACTIVE",
        ratePerHour: "250.00",
        description: `PlayStation 5 Console ${i}`
      }
    });
  }

  console.log("2 PS5 consoles created.");

  // 4. Create peak and off-peak pricing
  const pricingRules = [
    {
      name: "PC Off-Peak",
      seatType: "PC",
      ratePerHour: "150.00",
      isPeak: false,
      startTime: "10:00",
      endTime: "16:00"
    },
    {
      name: "PC Peak",
      seatType: "PC",
      ratePerHour: "180.00",
      isPeak: true,
      startTime: "16:00",
      endTime: "22:00"
    },
    {
      name: "PS5 Off-Peak",
      seatType: "PS5",
      ratePerHour: "250.00",
      isPeak: false,
      startTime: "10:00",
      endTime: "16:00"
    },
    {
      name: "PS5 Peak",
      seatType: "PS5",
      ratePerHour: "300.00",
      isPeak: true,
      startTime: "16:00",
      endTime: "22:00"
    }
  ];

  for (const rule of pricingRules) {
    const existing = await prisma.pricingRule.findFirst({
      where: { name: rule.name }
    });

    if (!existing) {
      await prisma.pricingRule.create({
        data: rule
      });
    }
  }

  console.log("Pricing rules created.");

  // 5. Create booking settings
  await prisma.settings.upsert({
    where: { id: 1 },
    update: {},
    create: {
      id: 1,
      depositPerSeat: "100.00",
      holdMinutes: 10,
      checkInGraceMinutes: 10,
      openingTime: "10:00",
      closingTime: "22:00",
      timezone: "Asia/Kathmandu",
      refundPolicy: "Refund policy to be configured."
    }
  });

  console.log("Playnex settings created.");
  console.log("Database seeding completed successfully!");
}

main()
  .catch((error) => {
    console.error("Seeding failed:", error.message);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
