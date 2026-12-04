
const express = require("express");
const Joi = require("joi");
const multer = require("multer");

const controller = require(
  "../controllers/profile.controller"
);

const protect = require(
  "../middlewares/auth.middleware"
);

const router = express.Router();

const upload = multer({
  storage: multer.memoryStorage(),

  limits: {
    fileSize: 3 * 1024 * 1024,
    files: 1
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

router.use(protect);

// ==========================================
// GET PROFILE
// ==========================================
router.get(
  "/",
  controller.getProfile
);

// ==========================================
// UPDATE PROFILE
// ==========================================
router.patch(
  "/",
  validate(
    Joi.object({
      name: Joi.string()
        .trim()
        .min(2)
        .max(80)
        .required()
    })
  ),
  controller.updateProfile
);

// ==========================================
// CHANGE PASSWORD
// ==========================================
router.patch(
  "/password",
  validate(
    Joi.object({
      currentPassword: Joi.string()
        .required(),

      newPassword: Joi.string()
        .min(12)
        .max(72)
        .required()
    })
  ),
  controller.changePassword
);

// ==========================================
// UPLOAD PROFILE PHOTO
// ==========================================
router.post(
  "/photo",

  (req, res, next) => {
    upload.single("photo")(
      req,
      res,
      error => {
        if (!error) {
          return next();
        }

        const wrapped = new Error(
          error.code === "LIMIT_FILE_SIZE"
            ? "Image must be 3 MB or smaller"
            : "Invalid photo upload"
        );

        wrapped.status =
          error.code === "LIMIT_FILE_SIZE"
            ? 413
            : 400;

        next(wrapped);
      }
    );
  },

  controller.uploadPhoto
);

module.exports = router;
