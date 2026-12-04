
const service = require(
  "../services/password-reset.service"
);

const asyncHandler = require(
  "../utils/asyncHandler"
);

exports.forgotPassword = asyncHandler(
  async (req, res) => {
    await service.requestPasswordReset(
      req.body.email
    );

    res.status(200).json({
      status: "success",
      data: null,
      message:
        "If this email is registered, password-reset instructions will be sent."
    });
  }
);

exports.resetPassword = asyncHandler(
  async (req, res) => {
    const result = await service.resetPassword(
      req.body.token,
      req.body.newPassword
    );

    res.status(200).json({
      status: "success",
      data: null,
      message: result.message
    });
  }
);
