const service = require("../services/availability.service");
const asyncHandler = require("../utils/asyncHandler");

exports.getAvailability = asyncHandler(async (req, res) => {
  const availability = await service.getAvailability(
    req.query,
    req.user.id
  );

  res.status(200).json({
    status: "success",
    data: availability,
    message: "Seat availability fetched successfully"
  });
});