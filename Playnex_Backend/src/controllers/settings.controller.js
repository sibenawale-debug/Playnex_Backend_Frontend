const service = require("../services/settings.service");
const asyncHandler = require("../utils/asyncHandler");

exports.getSettings = asyncHandler(async (req, res) => {
  const settings = await service.getSettings();

  res.json({
    status: "success",
    data: { settings },
    message: "Settings fetched successfully"
  });
});

exports.updateSettings = asyncHandler(async (req, res) => {
  const settings = await service.updateSettings(req.body);

  res.json({
    status: "success",
    data: { settings },
    message: "Settings updated successfully"
  });
});