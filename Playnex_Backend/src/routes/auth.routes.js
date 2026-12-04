
const express = require("express");
const Joi = require("joi");

const controller = require("../controllers/auth.controller");
const protect = require("../middlewares/auth.middleware");
const allowRoles = require("../middlewares/role.middleware");
const validate = require("../middlewares/validate.middleware");

const {
  loginLimiter,
  registerLimiter
} = require("../middlewares/rateLimit.middleware");

const router = express.Router();

const registerSchema = Joi.object({
  name: Joi.string().trim().min(2).max(80).required(),
  email: Joi.string()
    .trim()
    .lowercase()
    .email({ tlds: { allow: false } })
    .required(),
  password: Joi.string().min(12).max(128).required()
});

const loginSchema = Joi.object({
  email: Joi.string()
    .trim()
    .lowercase()
    .email({ tlds: { allow: false } })
    .required(),
  password: Joi.string().required()
});

// Public APIs
router.post(
  "/register",
  registerLimiter,
  validate(registerSchema),
  controller.register
);

router.post(
  "/login",
  loginLimiter,
  validate(loginSchema),
  controller.login
);

// Protected APIs
router.get("/me", protect, controller.me);

// Owner-only APIs
router.post(
  "/staff",
  protect,
  allowRoles("OWNER"),
  validate(registerSchema),
  controller.createStaff
);

// Temporary permission test
router.get(
  "/owner-test",
  protect,
  allowRoles("OWNER"),
  (req, res) => {
    res.json({
      status: "success",
      data: { role: req.user.role },
      message: "Owner access granted"
    });
  }
);

module.exports = router;
