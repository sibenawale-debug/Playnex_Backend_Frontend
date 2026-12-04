
const deviceService = require("../services/device.service");
const asyncHandler = require("../utils/asyncHandler");

exports.getAll = asyncHandler(async (req, res) => {
  const seats = await deviceService.getAll();

  res.status(200).json({
    status: "success",
    data: { seats },
    message: "Devices fetched successfully"
  });
});

exports.getOne = asyncHandler(async (req, res) => {
  const seat = await deviceService.getById(req.params.id);

  res.status(200).json({
    status: "success",
    data: { seat },
    message: "Device fetched successfully"
  });
});

exports.create = asyncHandler(async (req, res) => {
  const seat = await deviceService.create(req.body);

  res.status(201).json({
    status: "success",
    data: { seat },
    message: "Device created successfully"
  });
});

exports.update = asyncHandler(async (req, res) => {
  const seat = await deviceService.update(
    req.params.id,
    req.body
  );

  res.status(200).json({
    status: "success",
    data: { seat },
    message: "Device updated successfully"
  });
});

exports.changeStatus = asyncHandler(async (req, res) => {
  const seat = await deviceService.changeStatus(
    req.params.id,
    req.body.status,
    req.user.role
  );

  res.status(200).json({
    status: "success",
    data: { seat },
    message: "Device status updated"
  });
});

exports.disable = asyncHandler(async (req, res) => {
  const seat = await deviceService.disable(req.params.id);

  res.status(200).json({
    status: "success",
    data: { seat },
    message: "Device disabled successfully"
  });
});
