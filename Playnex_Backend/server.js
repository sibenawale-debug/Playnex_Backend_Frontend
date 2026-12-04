
require("dotenv").config();

const app = require("./src/app");

const { PORT } = require(
  "./src/config/env"
);

const { connectDB, pool } = require(
  "./src/config/db"
);

const prisma = require(
  "./src/config/prisma"
);

const {
  startCronJobs
} = require("./src/services/cron.service");

const startServer = async () => {
  try {
    // Check PostgreSQL connectivity.
    await connectDB();
    await prisma.$connect();

    const port = Number(PORT || 8080);

    const server = app.listen(port, () => {
      console.log(
        `Playnex Server Running on Port ${port}`
      );

      if (
        process.env.ENABLE_CRON !== "false"
      ) {
        startCronJobs();
      }
    });

    // Stop new requests during graceful shutdown.
    const shutdown = async signal => {
      console.log(
        `${signal}: shutting down Playnex`
      );

      server.close(async () => {
        await Promise.allSettled([
          prisma.$disconnect(),
          pool.end()
        ]);

        process.exit(0);
      });
    };

    process.on("SIGINT", () => {
      shutdown("SIGINT");
    });

    process.on("SIGTERM", () => {
      shutdown("SIGTERM");
    });

  } catch (error) {
    console.error(
      "Playnex startup failed:",
      error.message
    );

    await prisma.$disconnect().catch(() => {});
    process.exit(1);
  }
};

startServer();
