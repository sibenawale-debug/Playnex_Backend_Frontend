
const { extendSession } = require(
  "../services/session-extension.service"
);

const asyncHandler = require(
  "../utils/asyncHandler"
);

exports.extend = asyncHandler(async (req, res) => {
  const result = await extendSession(
    req.params.bookingId,
    req.body.minutes
  );

  res.status(200).json({
    status: "success",
    data: result,
    message: "Gaming session extended successfully"
  });
});
