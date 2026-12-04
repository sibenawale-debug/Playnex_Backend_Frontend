const express = require("express");
const Joi = require("joi");

const controller = require(
  "../controllers/availability.controller"
);

const protect = require("../middlewares/auth.middleware");

const router = express.Router();

const dateSchema = Joi.string()
  .isoDate()
  .pattern(/(Z|[+-]\d{2}:\d{2})$/)
  .required();

router.get(
  "/",
  protect,
  (req, res, next) => {
    const schema = Joi.object({
      startAt: dateSchema,
      endAt: dateSchema
    });

    const { error, value } = schema.validate(req.query);

    if (error) {
      return res.status(400).json({
        status: "error",
        data: null,
        message: error.details[0].message
      });
    }

    
    next();
  },
  controller.getAvailability
);

module.exports = router;