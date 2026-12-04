
const service = require(
  "../services/profile.service"
);

const asyncHandler = require(
  "../utils/asyncHandler"
);

const photoService = require(
  "../services/profile-photo.service"
);

exports.getProfile = asyncHandler(
  async (req, res) => {
    const profile = await service.getProfile(
      req.user.id
    );

    res.status(200).json({
      status: "success",
      data: { profile },
      message: "Profile fetched"
    });
  }
);

exports.updateProfile = asyncHandler(
  async (req, res) => {
    const profile = await service.updateProfile(
      req.user.id,
      req.body
    );

    res.status(200).json({
      status: "success",
      data: { profile },
      message: "Profile updated"
    });
  }
);

exports.changePassword = asyncHandler(
  async (req, res) => {
    const result = await service.changePassword(
      req.user.id,
      req.body.currentPassword,
      req.body.newPassword
    );

    res.status(200).json({
      status: "success",
      data: null,
      message: result.message
    });
  }
);


exports.uploadPhoto = asyncHandler(
  async (req, res) => {
    const profile =
      await photoService.uploadProfilePhoto(
        req.user.id,
        req.file
      );

    res.status(200).json({
      status: "success",
      data: { profile },
      message: "Profile photo uploaded"
    });
  }
);
