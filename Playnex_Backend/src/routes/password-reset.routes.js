
const express = require("express");
const Joi = require("joi");

const { rateLimit } = require(
  "express-rate-limit"
);

const controller = require(
  "../controllers/password-reset.controller"
);

const router = express.Router();

const limiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 5,
  standardHeaders: "draft-7",
  legacyHeaders: false,

  message: {
    status: "error",
    data: null,
    message:
      "Too many password-reset requests. Try again later."
  }
});

function validate(schema) {
  return (req, res, next) => {
    const { error, value } = schema.validate(
      req.body,
      {
        abortEarly: false,
        stripUnknown: false
      }
    );

    if (error) {
      return res.status(400).json({
        status: "error",
        data: null,
        message: error.details[0].message
      });
    }

    req.body = value;
    next();
  };
}

const forgotSchema = Joi.object({
  email: Joi.string()
    .email()
    .trim()
    .lowercase()
    .required()
});

const resetSchema = Joi.object({
  token: Joi.string()
    .pattern(/^[a-f0-9]{64}$/)
    .required(),

  newPassword: Joi.string()
    .min(12)
    .max(72)
    .required()
});

router.post(
  "/forgot-password",
  limiter,
  validate(forgotSchema),
  controller.forgotPassword
);

router.post(
  "/reset-password",
  limiter,
  validate(resetSchema),
  controller.resetPassword
);

module.exports = router;
