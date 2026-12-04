
const express = require("express");

const controller = require(
  "../controllers/khalti.controller"
);

const protect = require(
  "../middlewares/auth.middleware"
);

const allowRoles = require(
  "../middlewares/role.middleware"
);

const router = express.Router();

// Public return URL used by Khalti.
// Its controller verifies with Khalti's API.
router.get("/return", controller.callback);

// Everything below requires JWT.
router.use(protect);

// GAMER: Deposit payment
router.post(
  "/:bookingId/deposit",
  allowRoles("GAMER"),
  controller.initiateDeposit
);

// GAMER: Outstanding balance
router.post(
  "/:bookingId/balance",
  allowRoles("GAMER"),
  controller.initiateBalance
);

// GAMER/STAFF/OWNER: Payment verification
router.get(
  "/:id/status",
  allowRoles("GAMER", "STAFF", "OWNER"),
  controller.getStatus
);

module.exports = router;
