
const service = require(
  "../services/notification.service"
);

const asyncHandler = require(
  "../utils/asyncHandler"
);

// GET NOTIFICATIONS
exports.getNotifications = asyncHandler(
  async (req, res) => {
    const result = await service.getNotifications(
      req.user.id,
      req.query
    );

    res.status(200).json({
      status: "success",
      data: result,
      message: "Notifications fetched"
    });
  }
);

// MARK ONE AS READ
exports.markAsRead = asyncHandler(
  async (req, res) => {
    const notification = await service.markAsRead(
      req.params.id,
      req.user.id
    );

    res.status(200).json({
      status: "success",
      data: { notification },
      message: "Notification marked as read"
    });
  }
);

// MARK ALL AS READ
exports.markAllAsRead = asyncHandler(
  async (req, res) => {
    const count = await service.markAllAsRead(
      req.user.id
    );

    res.status(200).json({
      status: "success",
      data: { updatedCount: count },
      message: "All notifications marked as read"
    });
  }
);
