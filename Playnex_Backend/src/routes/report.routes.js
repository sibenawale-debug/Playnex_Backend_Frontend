
const express = require("express");
const Joi = require("joi");

const controller = require(
  "../controllers/report.controller"
);

const protect = require(
  "../middlewares/auth.middleware"
);

const allowRoles = require(
  "../middlewares/role.middleware"
);

const router = express.Router();

router.use(protect);
router.use(allowRoles("OWNER"));

const querySchema = Joi.object({
  from: Joi.string()
    .isoDate()
    .pattern(/(Z|[+-]\d{2}:\d{2})$/),

  to: Joi.string()
    .isoDate()
    .pattern(/(Z|[+-]\d{2}:\d{2})$/)
});

router.use((req, res, next) => {
  const { error, value } = querySchema.validate(
    req.query,
    { stripUnknown: false }
  );

  if (error) {
    return res.status(400).json({
      status: "error",
      data: null,
      message: error.details[0].message
    });
  }

  req.reportFilters = value;
  next();
});

router.get(
  "/dashboard",
  controller.dashboard
);

router.get(
  "/revenue/daily",
  controller.dailyRevenue
);

router.get(
  "/revenue/export",
  controller.revenueCsv
);

router.get(
  "/devices",
  controller.deviceUsage
);

module.exports = router;
