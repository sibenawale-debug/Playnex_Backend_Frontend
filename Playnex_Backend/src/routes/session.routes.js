
const express = require("express");
const Joi = require("joi");

const controller = require(
  "../controllers/session.controller"
);

const extensionController = require(
  "../controllers/session-extension.controller"
);

const protect = require(
  "../middlewares/auth.middleware"
);

const allowRoles = require(
  "../middlewares/role.middleware"
);

const router = express.Router();

router.use(protect);

// ========================================
// GET ACTIVE GAMING SESSIONS
// STAFF / OWNER
// ========================================
router.get(
  "/active",
  allowRoles("STAFF", "OWNER"),
  controller.activeSessions
);

// ========================================
// START GAMING SESSION
// STAFF / OWNER
// ========================================
router.post(
  "/:bookingId/start",
  allowRoles("STAFF", "OWNER"),
  controller.startSession
);

// ========================================
// EXTEND GAMING SESSION
// STAFF / OWNER
// ========================================
router.post(
  "/:bookingId/extend",
  allowRoles("STAFF", "OWNER"),
  (req, res, next) => {
    const schema = Joi.object({
      minutes: Joi.number()
        .integer()
        .valid(60)
        .required()
    });

    const { error, value } =
      schema.validate(req.body);

    if (error) {
      return res.status(400).json({
        status: "error",
        data: null,
        message: error.details[0].message
      });
    }

    req.body = value;
    next();
  },
  extensionController.extend
);

// ========================================
// STOP GAMING SESSION
// STAFF / OWNER
// ========================================
router.post(
  "/:bookingId/stop",
  allowRoles("STAFF", "OWNER"),
  controller.stopSession
);

// ========================================
// GET SESSION TIMER AND BILLING
// GAMER (OWN), STAFF, OWNER
// ========================================
router.get(
  "/:bookingId",
  allowRoles("GAMER", "STAFF", "OWNER"),
  controller.getSession
);

module.exports = router;
