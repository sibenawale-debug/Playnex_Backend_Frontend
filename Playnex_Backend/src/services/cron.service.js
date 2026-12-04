
const cron = require("node-cron");

// Day 7: Expire unpaid booking holds
const {
  expirePendingHolds
} = require("./hold.service");

// Day 9: Automatic no-show detection
const {
  processNoShows
} = require("./checkin.service");

// Day 10: Automatically complete gaming sessions
const {
  closeDueSessions
} = require("./session.service");

// Days 11–12: Waitlist notifications
const {
  processWaitlist
} = require("./waitlist-processor.service");

// Day 14: In-app booking and session reminders
const {
  createReminders
} = require("./notification-jobs.service");

// Days 15–19: Khalti payment reconciliation
const {
  reconcilePendingKhaltiPayments
} = require("./khalti-payment.service");

let started = false;

const startCronJobs = () => {
  if (started) return;

  started = true;

  cron.schedule(
    "* * * * *",
    async () => {
      const jobs = [
        ["KHALTI PAYMENTS", reconcilePendingKhaltiPayments],
        ["EXPIRE BOOKING HOLDS", expirePendingHolds],
        ["DETECT NO-SHOWS", processNoShows],
        ["COMPLETE GAMING SESSIONS", closeDueSessions],
        ["PROCESS WAITLIST", processWaitlist],
        ["CREATE REMINDERS", createReminders]
      ];

      for (const [name, job] of jobs) {
        try {
          const result = await job();

          if (
            typeof result === "number" &&
            result > 0
          ) {
            console.log(
              `[CRON ${name}] Processed ${result}`
            );
          }
        } catch (error) {
          console.error(
            `[CRON ${name} ERROR]`,
            error.message
          );
        }
      }
    },
    {
      name: "playnex-main-cron",
      noOverlap: true
    }
  );

  console.log(
    "Playnex cron started: Khalti, holds, " +
    "no-shows, sessions, waitlist and in-app reminders"
  );
};

module.exports = {
  startCronJobs
};
