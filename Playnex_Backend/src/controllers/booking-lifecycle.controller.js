
const service = require(
  "../services/booking-lifecycle.service"
);

const asyncHandler = require(
  "../utils/asyncHandler"
);

exports.cancelBooking = asyncHandler(
  async (req, res) => {
    const booking = await service.cancelBooking(
      req.params.id,
      req.user
    );

    let message = "Booking cancelled. Seats released.";

    if (booking.refundStatus === "REFUND_PENDING") {
      message =
        "Booking cancelled. eSewa refund requires manual processing.";
    } else if (
      booking.refundStatus === "MOCK_REFUNDED"
    ) {
      message =
        "Booking cancelled. Mock refund recorded.";
    } else if (
      booking.refundStatus === "FORFEITED"
    ) {
      message =
        "Booking cancelled. Deposit forfeited under the cancellation policy.";
    }

    res.status(200).json({
      status: "success",
      data: { booking },
      message
    });
  }
);

exports.myHistory = asyncHandler(
  async (req, res) => {
    const result = await service.listBookings({
      actor: req.user,
      ownOnly: true,
      filters: req.bookingFilters
    });

    res.status(200).json({
      status: "success",
      data: result,
      message: "Booking history fetched"
    });
  }
);

exports.allBookings = asyncHandler(
  async (req, res) => {
    const result = await service.listBookings({
      actor: req.user,
      filters: req.bookingFilters
    });

    res.status(200).json({
      status: "success",
      data: result,
      message: "Bookings fetched"
    });
  }
);
