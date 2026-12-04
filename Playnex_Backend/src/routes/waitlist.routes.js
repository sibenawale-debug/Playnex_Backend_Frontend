
const express = require("express");
const Joi = require("joi");

const controller = require(
  "../controllers/waitlist.controller"
);

const protect = require(
  "../middlewares/auth.middleware"
);

const allowRoles = require(
  "../middlewares/role.middleware"
);

const router = express.Router();

const waitlistSchema = Joi.object({
  seatIds: Joi.array()
    .items(Joi.string().uuid())
    .min(1)
    .max(18)
    .unique()
    .required(),

  startAt: Joi.string()
    .isoDate()
    .required(),

  endAt: Joi.string()
    .isoDate()
    .required()
});

function validateWaitlist(req, res, next) {
  const { error, value } = waitlistSchema.validate(
    req.body,
    { abortEarly: false }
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
}

router.use(protect);
router.use(allowRoles("GAMER"));

router.post(
  "/",
  validateWaitlist,
  controller.joinWaitlist
);

router.get(
  "/my",
  controller.myWaitlist
);

router.delete(
  "/:id",
  controller.cancelWaitlist
);

module.exports = router;
