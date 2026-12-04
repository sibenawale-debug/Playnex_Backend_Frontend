
const express = require("express");

const controller = require(
  "../controllers/notification.controller"
);

const protect = require(
  "../middlewares/auth.middleware"
);

const router = express.Router();

router.use(protect);

// Get notifications
router.get(
  "/",
  controller.getNotifications
);

// Mark all notifications as read
router.patch(
  "/read-all",
  controller.markAllAsRead
);

// Mark one notification as read
router.patch(
  "/:id/read",
  controller.markAsRead
);

module.exports = router;
