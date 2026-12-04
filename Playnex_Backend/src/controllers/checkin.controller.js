
const service = require(
  "../services/checkin.service"
);

const asyncHandler = require(
  "../utils/asyncHandler"
);

const httpError = require(
  "../utils/httpError"
);

// --------------------------------------
// GET BOOKING QR CODE
// --------------------------------------
exports.getQr = asyncHandler(async (req, res) => {
  const ticket = await service.getBookingQr(
    req.params.id,
    req.user
  );

  res.status(200).json({
    status: "success",
    data: { ticket },
    message: "Booking QR code generated"
  });
});

// --------------------------------------
// STAFF / OWNER QR CHECK-IN
// --------------------------------------
exports.checkIn = asyncHandler(async (req, res) => {
  const { qrText } = req.body || {};

  if (!qrText) {
    throw httpError(400, "qrText is required");
  }

  const booking = await service.checkInWithQr(
    qrText
  );

  res.status(200).json({
    status: "success",
    data: { booking },
    message: "Gamer checked in successfully"
  });
});

// --------------------------------------
// STAFF / OWNER MANUAL NO-SHOW
// --------------------------------------
exports.markNoShow = asyncHandler(
  async (req, res) => {
    const booking = await service.markNoShow(
      req.params.id
    );

    res.status(200).json({
      status: "success",
      data: { booking },
      message:
        "Booking marked no-show. Seats released."
    });
  }
);
