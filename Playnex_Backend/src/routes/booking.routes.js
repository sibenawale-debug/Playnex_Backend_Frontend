
const express = require("express");
const Joi = require("joi");

const bookingController = require(
  "../controllers/booking.controller"
);

const lifecycleController = require(
  "../controllers/booking-lifecycle.controller"
);

const checkinController = require(
  "../controllers/checkin.controller"
);

const protect = require(
  "../middlewares/auth.middleware"
);

const allowRoles = require(
  "../middlewares/role.middleware"
);

const validate = require(
  "../middlewares/validate.middleware"
);

const router = express.Router();

const dateSchema = Joi.string()
  .isoDate()
  .pattern(/(Z|[+-]\d{2}:\d{2})$/)
  .required();

const createBookingSchema = Joi.object({
  seatIds: Joi.array()
    .items(Joi.string().uuid())
    .min(1)
    .max(18)
    .unique()
    .required(),

  startAt: dateSchema,
  endAt: dateSchema
});

const listQuerySchema = Joi.object({
  page: Joi.number()
    .integer()
    .min(1)
    .default(1),

  limit: Joi.number()
    .integer()
    .min(1)
    .max(50)
    .default(10),

  status: Joi.string().valid(
    "PENDING_DEPOSIT",
    "CONFIRMED",
    "CHECKED_IN",
    "IN_PROGRESS",
    "COMPLETED",
    "CANCELLED",
    "EXPIRED",
    "NO_SHOW"
  ),

  gamerId: Joi.string().uuid(),

  from: Joi.string().isoDate(),
  to: Joi.string().isoDate()
});

function validateListQuery(req, res, next) {
  const { error, value } = listQuerySchema.validate(
    req.query,
    {
      abortEarly: false,
      stripUnknown: false
    }
  );

  if (error) {
    return res.status(400).json({
      status: "error",
      data: null,
      message: error.details[0].message
    });
  }

  if (
    value.from &&
    value.to &&
    new Date(value.from) > new Date(value.to)
  ) {
    return res.status(400).json({
      status: "error",
      data: null,
      message: "Invalid date range"
    });
  }

  req.bookingFilters = value;
  next();
}

// All booking routes are authenticated.
router.use(protect);

// ==========================================
// CREATE BOOKING
// ==========================================
router.post(
  "/",
  allowRoles("GAMER"),
  validate(createBookingSchema),
  bookingController.create
);

// ==========================================
// GAMER BOOKING HISTORY
// ==========================================
router.get(
  "/my",
  allowRoles("GAMER"),
  validateListQuery,
  lifecycleController.myHistory
);

// ==========================================
// STAFF / OWNER BOOKING LIST
// ==========================================
router.get(
  "/",
  allowRoles("OWNER", "STAFF"),
  validateListQuery,
  lifecycleController.allBookings
);

// ==========================================
// DAY 9: QR GENERATION
// ==========================================
router.get(
  "/:id/qr",
  allowRoles("GAMER", "STAFF", "OWNER"),
  checkinController.getQr
);

// ==========================================
// DAY 9: QR CHECK-IN
// ==========================================
router.post(
  "/check-in",
  allowRoles("STAFF", "OWNER"),
  checkinController.checkIn
);

// ==========================================
// DAY 9: NO-SHOW
// ==========================================
router.post(
  "/:id/no-show",
  allowRoles("STAFF", "OWNER"),
  checkinController.markNoShow
);

// ==========================================
// DAY 8+: CANCEL BOOKING
// ==========================================
router.post(
  "/:id/cancel",
  allowRoles("GAMER", "STAFF", "OWNER"),
  lifecycleController.cancelBooking
);

module.exports = router;
