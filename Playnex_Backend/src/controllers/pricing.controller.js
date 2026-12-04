const service = require("../services/pricing.service");
const asyncHandler = require("../utils/asyncHandler");

exports.getRules = asyncHandler(async (req, res) => {
  const rules = await service.getRules();

  res.json({
    status: "success",
    data: { rules },
    message: "Pricing rules fetched"
  });
});

exports.createRule = asyncHandler(async (req, res) => {
  const rule = await service.createRule(req.body);

  res.status(201).json({
    status: "success",
    data: { rule },
    message: "Pricing rule created"
  });
});

exports.updateRule = asyncHandler(async (req, res) => {
  const rule = await service.updateRule(
    req.params.id,
    req.body
  );

  res.json({
    status: "success",
    data: { rule },
    message: "Pricing rule updated"
  });
});

exports.disableRule = asyncHandler(async (req, res) => {
  const rule = await service.disableRule(req.params.id);

  res.json({
    status: "success",
    data: { rule },
    message: "Pricing rule disabled"
  });
});

exports.quote = asyncHandler(async (req, res) => {
  const quote = await service.getQuote(req.body);

  res.json({
    status: "success",
    data: { quote },
    message: "Price calculated successfully"
  });
});