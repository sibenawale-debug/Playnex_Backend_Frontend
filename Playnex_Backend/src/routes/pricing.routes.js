
const express = require("express");
const Joi = require("joi");

const controller = require("../controllers/pricing.controller");
const protect = require("../middlewares/auth.middleware");
const allowRoles = require("../middlewares/role.middleware");
const validate = require("../middlewares/validate.middleware");

const router = express.Router();

const hhmm = Joi.string().pattern(
  /^([01]\d|2[0-3]):[0-5]\d$/
);

const ruleFields = {
  name: Joi.string().trim().min(2).max(100),
  seatType: Joi.string().valid("PC", "PS5", "VR"),
  ratePerHour: Joi.number().positive().precision(2),
  isPeak: Joi.boolean(),
  startTime: hhmm,
  endTime: hhmm,
  minDurationMinutes: Joi.number()
    .integer().min(1).max(480),
  isActive: Joi.boolean()
};

const createRuleSchema = Joi.object({
  ...ruleFields,
  name: ruleFields.name.required(),
  seatType: ruleFields.seatType.required(),
  ratePerHour: ruleFields.ratePerHour.required(),
  startTime: hhmm.required(),
  endTime: hhmm.required()
});

const updateRuleSchema = Joi.object(ruleFields).min(1);

const quoteSchema = Joi.object({
  seatIds: Joi.array().items(
    Joi.string().uuid().required()
  ).min(1).max(18).unique().required(),

  startAt: Joi.string().isoDate()
    .pattern(/(Z|[+-]\d{2}:\d{2})$/)
    .required(),

  endAt: Joi.string().isoDate()
    .pattern(/(Z|[+-]\d{2}:\d{2})$/)
    .required()
});

// Public: view prices
router.get("/rules", controller.getRules);

// Logged-in users: calculate price
router.post(
  "/quote",
  protect,
  validate(quoteSchema),
  controller.quote
);

// Owner: manage rules
router.post(
  "/rules",
  protect,
  allowRoles("OWNER"),
  validate(createRuleSchema),
  controller.createRule
);

router.patch(
  "/rules/:id",
  protect,
  allowRoles("OWNER"),
  validate(updateRuleSchema),
  controller.updateRule
);

router.delete(
  "/rules/:id",
  protect,
  allowRoles("OWNER"),
  controller.disableRule
);

module.exports = router;
