
const service = require(
  "../services/session.service"
);

const asyncHandler = require(
  "../utils/asyncHandler"
);

exports.startSession = asyncHandler(
  async (req, res) => {
    const session = await service.startSession(
      req.params.bookingId
    );

    res.status(201).json({
      status: "success",
      data: { session },
      message: "Gaming session started successfully"
    });
  }
);

exports.getSession = asyncHandler(
  async (req, res) => {
    const session = await service.getSession(
      req.params.bookingId,
      req.user
    );

    res.status(200).json({
      status: "success",
      data: { session },
      message: "Gaming session fetched successfully"
    });
  }
);

exports.stopSession = asyncHandler(
  async (req, res) => {
    const session = await service.stopSession(
      req.params.bookingId
    );

    res.status(200).json({
      status: "success",
      data: { session },
      message:
        "Gaming session completed. Billing calculated and seats released."
    });
  }
);

exports.activeSessions = asyncHandler(
  async (req, res) => {
    const sessions =
      await service.getActiveSessions();

    res.status(200).json({
      status: "success",
      data: {
        sessions,
        count: sessions.length
      },
      message: "Active gaming sessions fetched"
    });
  }
);
