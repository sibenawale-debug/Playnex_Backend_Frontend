
const bookingService = require("../services/booking.service");
const asyncHandler = require("../utils/asyncHandler");

// POST /api/bookings
exports.create = asyncHandler(async (req, res) => {
  const result = await bookingService.createBooking(
    req.user.id,
    req.body
  );

  res.status(201).json({
    status: "success",
    data: result,
    message: "Seats held until deposit deadline"
  });
});

// GET /api/bookings/my
exports.getMyBookings = asyncHandler(async (req, res) => {
  const bookings = await bookingService.getMyBookings(
    req.user.id
  );

  res.status(200).json({
    status: "success",
    data: { bookings },
    message: "Booking history fetched successfully"
  });
});
