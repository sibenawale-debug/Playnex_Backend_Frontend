
const fs = require("node:fs");
const path = require("node:path");
const { execFileSync } = require("node:child_process");

const root = path.resolve(__dirname, "..");

const requiredFiles = [
  // Core
  "server.js",
  "src/app.js",
  "src/config/db.js",
  "src/config/prisma.js",

  // Authentication
  "src/routes/auth.routes.js",
  "src/middlewares/auth.middleware.js",
  "src/middlewares/role.middleware.js",
  "src/middlewares/error.middleware.js",

  // Bookings
  "src/routes/booking.routes.js",
  "src/services/booking.service.js",
  "src/services/booking-lifecycle.service.js",
  "src/services/availability.service.js",
  "src/services/hold.service.js",

  // QR and sessions
  "src/services/checkin.service.js",
  "src/services/session.service.js",
  "src/routes/session.routes.js",

  // Waitlist and notifications
  "src/services/waitlist.service.js",
  "src/services/waitlist-processor.service.js",
  "src/services/notification.service.js",
  "src/services/notification-jobs.service.js",
  "src/services/push.service.js",
  "src/routes/device-token.routes.js",

  // eSewa
  "src/config/esewa.js",
  "src/utils/esewa.js",
  "src/services/esewa-payment.service.js",
  "src/controllers/payment.controller.js",
  "src/routes/payment.routes.js",

  // Feedback
  "src/services/feedback.service.js",
  "src/controllers/feedback.controller.js",
  "src/routes/feedback.routes.js",

  // Tournaments
  "src/services/tournament.service.js",
  "src/controllers/tournament.controller.js",
  "src/routes/tournament.routes.js",

  // Reports
  "src/services/report.service.js",
  "src/controllers/report.controller.js",
  "src/routes/report.routes.js",

  // Scheduler
  "src/services/cron.service.js"
];

const ignoredDirectories = new Set([
  "node_modules",
  ".git",
  ".next",
  "dist",
  "build",
  "coverage"
]);

const errors = [];
let checked = 0;

// Check important files exist
for (const relativePath of requiredFiles) {
  const absolutePath = path.join(
    root,
    relativePath
  );

  if (!fs.existsSync(absolutePath)) {
    errors.push(
      `Missing file: ${relativePath}`
    );
  }
}

// Discover JavaScript files recursively
function collectJavaScriptFiles(directory) {
  const results = [];

  for (const entry of fs.readdirSync(directory, {
    withFileTypes: true
  })) {
    const absolutePath = path.join(
      directory,
      entry.name
    );

    if (entry.isDirectory()) {
      if (!ignoredDirectories.has(entry.name)) {
        results.push(
          ...collectJavaScriptFiles(absolutePath)
        );
      }
      continue;
    }

    if (
      entry.isFile() &&
      (
        entry.name.endsWith(".js") ||
        entry.name.endsWith(".cjs") ||
        entry.name.endsWith(".mjs")
      )
    ) {
      results.push(absolutePath);
    }
  }

  return results;
}

const files = collectJavaScriptFiles(root);

for (const file of files) {
  const relativePath = path.relative(root, file);

  try {
    execFileSync(
      process.execPath,
      ["--check", file],
      { stdio: "pipe" }
    );

    console.log(`[OK] ${relativePath}`);
    checked++;
  } catch (error) {
    const details =
      error.stderr?.toString() ||
      error.message;

    errors.push(
      `Syntax error in ${relativePath}\n${details}`
    );
  }
}

console.log("\n================================");
console.log("PLAYNEX BACKEND SOURCE AUDIT");
console.log("================================");
console.log(`Files syntax-checked: ${checked}`);
console.log(`Problems found: ${errors.length}`);

if (errors.length > 0) {
  for (const error of errors) {
    console.error(`\n[ERROR] ${error}`);
  }

  process.exitCode = 1;
} else {
  console.log("Source syntax audit passed");
}
