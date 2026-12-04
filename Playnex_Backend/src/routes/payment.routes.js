
const express = require("express");

const controller = require(
  "../controllers/payment.controller"
);

const protect = require(
  "../middlewares/auth.middleware"
);

const allowRoles = require(
  "../middlewares/role.middleware"
);

const router = express.Router();

// All shared payment routes require login.
router.use(protect);

// ============================================
// GAMER PAYMENT HISTORY
// ============================================
router.get(
  "/my",
  allowRoles("GAMER"),
  controller.myPayments
);

// ============================================
// STAFF / OWNER PAYMENT REVIEWS
// ============================================
router.get(
  "/review",
  allowRoles("STAFF", "OWNER"),
  controller.reviewPayments
);

// ============================================
// PAYMENT RECEIPT
// ============================================
router.get(
  "/:id/receipt",
  allowRoles("GAMER", "STAFF", "OWNER"),
  controller.receipt
);

// ============================================
// PROVIDER-AWARE PAYMENT STATUS
// ============================================
router.get(
  "/:id/status",
  allowRoles("GAMER", "STAFF", "OWNER"),
  controller.getStatus
);

module.exports = router;
