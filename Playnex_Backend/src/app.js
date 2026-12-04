
require("dotenv").config();

const express = require("express");
const cors = require("cors");
const helmet = require("helmet");
const path = require("node:path");

const { rateLimit } = require(
  "express-rate-limit"
);

const { pool } = require("./config/db");

// ==========================================
// EXISTING ROUTES
// ==========================================

// Authentication
const authRoutes = require(
  "./routes/auth.routes"
);

// Devices and pricing
const deviceRoutes = require(
  "./routes/device.routes"
);

const pricingRoutes = require(
  "./routes/pricing.routes"
);

const settingsRoutes = require(
  "./routes/settings.routes"
);

// Availability and bookings
const availabilityRoutes = require(
  "./routes/availability.routes"
);

const bookingRoutes = require(
  "./routes/booking.routes"
);

// Gaming sessions
const sessionRoutes = require(
  "./routes/session.routes"
);

// Waitlist and in-app notifications
const waitlistRoutes = require(
  "./routes/waitlist.routes"
);

const notificationRoutes = require(
  "./routes/notification.routes"
);

// Shared payment history, receipts and reviews
const paymentRoutes = require(
  "./routes/payment.routes"
);

// Khalti payments
const khaltiRoutes = require(
  "./routes/khalti.routes"
);

// Feedback
const feedbackRoutes = require(
  "./routes/feedback.routes"
);

// Tournaments
const tournamentRoutes = require(
  "./routes/tournament.routes"
);

// Owner dashboard
const reportRoutes = require(
  "./routes/report.routes"
);

// ==========================================
// NEW ROUTES
// ==========================================

// Forgot and reset password
const passwordResetRoutes = require(
  "./routes/password-reset.routes"
);

// User profile and profile photos
const profileRoutes = require(
  "./routes/profile.routes"
);

// Error handler
const errorHandler = require(
  "./middlewares/error.middleware"
);

const app = express();

app.disable("x-powered-by");

const isProduction =
  process.env.NODE_ENV === "production";

if (process.env.TRUST_PROXY === "true") {
  app.set("trust proxy", 1);
}

// ==========================================
// GLOBAL MIDDLEWARE
// ==========================================

app.use(helmet());

const allowedOrigins = (
  process.env.CORS_ORIGINS || ""
)
  .split(",")
  .map(origin => origin.trim())
  .filter(Boolean);

const developmentOrigins = [
  "http://localhost:3000",
  "http://localhost:5173",
  "http://localhost:8080",
  "http://127.0.0.1:3000",
  "http://127.0.0.1:5173"
];

app.use(cors({
  origin(origin, callback) {
    if (!origin) {
      return callback(null, true);
    }

    if (
      allowedOrigins.includes(origin) ||
      (
        !isProduction &&
        developmentOrigins.includes(origin)
      )
    ) {
      return callback(null, true);
    }

    const error = new Error(
      "CORS origin not allowed"
    );

    error.status = 403;
    return callback(error);
  },

  methods: [
    "GET",
    "POST",
    "PUT",
    "PATCH",
    "DELETE",
    "OPTIONS"
  ],

  allowedHeaders: [
    "Content-Type",
    "Authorization"
  ]
}));

app.use(
  express.json({
    limit: "100kb"
  })
);

// ==========================================
// PROFILE PHOTO FILES
// ==========================================

app.use(
  "/uploads",
  express.static(
    path.resolve(
      __dirname,
      "../uploads"
    ),
    {
      index: false,
      dotfiles: "deny",
      maxAge: "1d"
    }
  )
);

// ==========================================
// RATE LIMITERS
// ==========================================

const apiLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: isProduction ? 300 : 1000,
  standardHeaders: "draft-7",
  legacyHeaders: false,

  message: {
    status: "error",
    data: null,
    message: "Too many requests"
  }
});

const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: isProduction ? 30 : 100,
  standardHeaders: "draft-7",
  legacyHeaders: false,

  message: {
    status: "error",
    data: null,
    message:
      "Too many authentication requests"
  }
});

const paymentLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: isProduction ? 60 : 200,
  standardHeaders: "draft-7",
  legacyHeaders: false,

  message: {
    status: "error",
    data: null,
    message:
      "Too many payment requests"
  }
});

// ==========================================
// HEALTH CHECK
// ==========================================

app.get(
  "/api/health",
  async (req, res) => {
    try {
      await pool.query("SELECT 1");

      res.status(200).json({
        status: "success",
        data: {
          database: "connected"
        },
        message: "Playnex API is healthy"
      });
    } catch {
      res.status(503).json({
        status: "error",
        data: null,
        message: "Database connection failed"
      });
    }
  }
);

// ==========================================
// API ROUTES
// ==========================================

app.use("/api", apiLimiter);

// ==========================================
// AUTHENTICATION
// ==========================================

// Apply authentication rate limiter once
app.use("/api/auth", authLimiter);

app.use(
  "/api/auth",
  passwordResetRoutes
);

app.use(
  "/api/auth",
  authRoutes
);

// ==========================================
// USER PROFILE
// ==========================================

app.use(
  "/api/profile",
  profileRoutes
);

// ==========================================
// GAMING SEATS AND PRICING
// ==========================================

app.use(
  "/api/seats",
  deviceRoutes
);

app.use(
  "/api/pricing",
  pricingRoutes
);

app.use(
  "/api/settings",
  settingsRoutes
);

// ==========================================
// BOOKINGS
// ==========================================

app.use(
  "/api/availability",
  availabilityRoutes
);

app.use(
  "/api/bookings",
  bookingRoutes
);

// ==========================================
// GAMING SESSIONS
// ==========================================

app.use(
  "/api/sessions",
  sessionRoutes
);

// ==========================================
// WAITLIST
// ==========================================

app.use(
  "/api/waitlist",
  waitlistRoutes
);

// ==========================================
// IN-APP NOTIFICATIONS
// ==========================================

app.use(
  "/api/notifications",
  notificationRoutes
);

// ==========================================
// PAYMENT ROUTES
// ==========================================

// Khalti: new payments and verification
app.use(
  "/api/payments/khalti",
  paymentLimiter,
  khaltiRoutes
);

// Shared payment history, receipts and reviews
app.use(
  "/api/payments",
  paymentLimiter,
  paymentRoutes
);

// ==========================================
// GAMER FEEDBACK
// ==========================================

app.use(
  "/api/feedback",
  feedbackRoutes
);

// ==========================================
// TOURNAMENTS
// ==========================================

app.use(
  "/api/tournaments",
  tournamentRoutes
);

// ==========================================
// OWNER DASHBOARD
// ==========================================

app.use(
  "/api/admin",
  reportRoutes
);

// ==========================================
// UNKNOWN ROUTES
// ==========================================

app.use((req, res) => {
  res.status(404).json({
    status: "error",
    data: null,
    message: "Route not found"
  });
});

// ==========================================
// GLOBAL ERROR HANDLER
// ==========================================

app.use(errorHandler);

module.exports = app;
