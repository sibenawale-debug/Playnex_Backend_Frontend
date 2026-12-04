
const express = require("express");
const Joi = require("joi");

const controller = require(
  "../controllers/feedback.controller"
);

const protect = require(
  "../middlewares/auth.middleware"
);

const allowRoles = require(
  "../middlewares/role.middleware"
);

const router = express.Router();

const feedbackSchema = Joi.object({
  bookingId: Joi.string().uuid().required(),
  rating: Joi.number().integer().min(1).max(5).required(),
  comment: Joi.string().trim().max(500).allow("", null)
});

const editSchema = Joi.object({
  rating: Joi.number().integer().min(1).max(5),
  comment: Joi.string().trim().max(500).allow("", null)
}).min(1);

function validate(schema) {
  return (req, res, next) => {
    const { error, value } = schema.validate(req.body, {
      abortEarly: false,
      stripUnknown: false
    });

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

router.use(protect);

// Gamer feedback
router.post(
  "/",
  allowRoles("GAMER"),
  validate(feedbackSchema),
  controller.create
);

router.get(
  "/my",
  allowRoles("GAMER"),
  controller.my
);

// Public to authenticated users
router.get("/summary", controller.summary);

router.get(
  "/",
  (req, res, next) => {
    const { error, value } = Joi.object({
      page: Joi.number().integer().min(1).default(1),
      limit: Joi.number().integer().min(1).max(50).default(10)
    }).validate(req.query);

    if (error) {
      return res.status(400).json({
        status: "error",
        data: null,
        message: error.details[0].message
      });
    }

    req.feedbackQuery = value;
    next();
  },
  controller.list
);

router.patch(
  "/:id",
  allowRoles("GAMER"),
  validate(editSchema),
  controller.update
);

router.patch(
  "/:id/visibility",
  allowRoles("OWNER", "STAFF"),
  validate(
    Joi.object({
      isVisible: Joi.boolean().required()
    })
  ),
  controller.moderate
);

module.exports = router;
