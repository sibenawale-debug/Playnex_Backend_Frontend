
const service = require("../services/feedback.service");
const asyncHandler = require("../utils/asyncHandler");

exports.create = asyncHandler(async (req, res) => {
  const feedback = await service.createFeedback(
    req.user.id,
    req.body
  );

  res.status(201).json({
    status: "success",
    data: { feedback },
    message: "Feedback submitted"
  });
});

exports.update = asyncHandler(async (req, res) => {
  const feedback = await service.updateFeedback(
    req.params.id,
    req.user.id,
    req.body
  );

  res.json({
    status: "success",
    data: { feedback },
    message: "Feedback updated and pending moderation"
  });
});

exports.my = asyncHandler(async (req, res) => {
  const feedback = await service.getMyFeedback(req.user.id);

  res.json({
    status: "success",
    data: { feedback }
  });
});

exports.list = asyncHandler(async (req, res) => {
  const result = await service.listFeedback(
    Number(req.feedbackQuery.page),
    Number(req.feedbackQuery.limit)
  );

  res.json({
    status: "success",
    data: result
  });
});

exports.summary = asyncHandler(async (req, res) => {
  res.json({
    status: "success",
    data: await service.getSummary()
  });
});

exports.moderate = asyncHandler(async (req, res) => {
  const feedback = await service.setVisibility(
    req.params.id,
    req.body.isVisible
  );

  res.json({
    status: "success",
    data: { feedback },
    message: "Feedback visibility updated"
  });
});
