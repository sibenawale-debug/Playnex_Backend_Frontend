
const express = require("express");
const Joi = require("joi");

const controller = require(
  "../controllers/tournament.controller"
);

const protect = require(
  "../middlewares/auth.middleware"
);

const allowRoles = require(
  "../middlewares/role.middleware"
);

const router = express.Router();

const timestamp = Joi.string()
  .isoDate()
  .pattern(/(Z|[+-]\d{2}:\d{2})$/)
  .required();

const createSchema = Joi.object({
  title: Joi.string().trim().min(3).max(120).required(),

  description: Joi.string()
    .trim()
    .max(1000)
    .allow("", null),

  seatIds: Joi.array()
    .items(Joi.string().uuid())
    .min(1)
    .max(18)
    .unique()
    .required(),

  startAt: timestamp,
  endAt: timestamp,
  registrationClosesAt: timestamp,

  maxParticipants: Joi.number()
    .integer()
    .min(2)
    .max(128)
    .required()
});

function validate(schema) {
  return (req, res, next) => {
    const { error, value } = schema.validate(
      req.body,
      { abortEarly: false }
    );

    if (error) {
      return res.status(400).json({
        status: "error",
        data: null,
        message: error.details[0].message
      });
    }

    req.body = value;
    next();
  };
}

router.use(protect);

// List and details: all authenticated users
router.get(
  "/",
  (req, res, next) => {
    const { error, value } = Joi.object({
      page: Joi.number().integer().min(1).default(1),
      limit: Joi.number().integer().min(1).max(50).default(10),
      status: Joi.string().valid(
        "OPEN", "CLOSED", "COMPLETED", "CANCELLED"
      )
    }).validate(req.query);

    if (error) {
      return res.status(400).json({
        status: "error",
        data: null,
        message: error.details[0].message
      });
    }

    req.tournamentFilters = value;
    next();
  },
  controller.list
);

router.get(
  "/my",
  allowRoles("GAMER"),
  controller.my
);

router.get("/:id", controller.details);

// Create tournament
router.post(
  "/",
  allowRoles("OWNER", "STAFF"),
  validate(createSchema),
  controller.create
);

// Gamer registration
router.post(
  "/:id/register",
  allowRoles("GAMER"),
  controller.register
);

router.delete(
  "/:id/register",
  allowRoles("GAMER"),
  controller.withdraw
);

// Owner/staff management
router.post(
  "/:id/close",
  allowRoles("OWNER", "STAFF"),
  controller.close
);

router.post(
  "/:id/complete",
  allowRoles("OWNER", "STAFF"),
  controller.complete
);

router.post(
  "/:id/cancel",
  allowRoles("OWNER", "STAFF"),
  controller.cancel
);

module.exports = router;
