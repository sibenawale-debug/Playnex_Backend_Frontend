const express = require("express");
const Joi = require("joi");

const controller = require("../controllers/settings.controller");
const protect = require("../middlewares/auth.middleware");
const allowRoles = require("../middlewares/role.middleware");
const validate = require("../middlewares/validate.middleware");

const router = express.Router();

const hhmm = Joi.string().pattern(
  /^([01]\d|2[0-3]):[0-5]\d$/
);

const settingsSchema = Joi.object({
  depositPerSeat: Joi.number().min(0).precision(2),
  holdMinutes: Joi.number().integer().min(1).max(60),
  checkInGraceMinutes: Joi.number()
    .integer().min(1).max(60),
  openingTime: hhmm,
  closingTime: hhmm,
  refundCutoffMinutes: Joi.number()
  .integer()
  .min(0)
  .max(10080),
  refundPolicy: Joi.string().trim().min(5).max(1000)
}).min(1);

// Public settings
router.get("/", controller.getSettings);

// Owner updates settings
router.patch(
  "/",
  protect,
  allowRoles("OWNER"),
  validate(settingsSchema),
  controller.updateSettings
);

module.exports = router;