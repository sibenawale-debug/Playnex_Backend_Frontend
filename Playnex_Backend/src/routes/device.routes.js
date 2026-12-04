
const express = require("express");
const Joi = require("joi");

const controller = require("../controllers/device.controller");
const protect = require("../middlewares/auth.middleware");
const allowRoles = require("../middlewares/role.middleware");
const validate = require("../middlewares/validate.middleware");

const router = express.Router();

const createSchema = Joi.object({
  code: Joi.string().trim().uppercase()
    .max(30).required(),
  type: Joi.string().valid("PC", "PS5", "VR").required(),
  status: Joi.string()
    .valid("ACTIVE", "MAINTENANCE", "INACTIVE")
    .default("ACTIVE"),
  ratePerHour: Joi.number().positive()
    .precision(2).required(),
  description: Joi.string().max(500).allow("", null)
});

const updateSchema = Joi.object({
  code: Joi.string().trim().uppercase().max(30),
  type: Joi.string().valid("PC", "PS5", "VR"),
  status: Joi.string()
    .valid("ACTIVE", "MAINTENANCE", "INACTIVE"),
  ratePerHour: Joi.number().positive().precision(2),
  description: Joi.string().max(500).allow("", null)
}).min(1);

const statusSchema = Joi.object({
  status: Joi.string()
    .valid("ACTIVE", "MAINTENANCE", "INACTIVE")
    .required()
});

// Public read access
router.get("/", controller.getAll);
router.get("/:id", controller.getOne);

// Owner creates and updates devices
router.post(
  "/",
  protect,
  allowRoles("OWNER"),
  validate(createSchema),
  controller.create
);

router.patch(
  "/:id",
  protect,
  allowRoles("OWNER"),
  validate(updateSchema),
  controller.update
);

// Owner or staff changes maintenance status
router.patch(
  "/:id/status",
  protect,
  allowRoles("OWNER", "STAFF"),
  validate(statusSchema),
  controller.changeStatus
);

// Owner disables a device
router.delete(
  "/:id",
  protect,
  allowRoles("OWNER"),
  controller.disable
);

module.exports = router;
