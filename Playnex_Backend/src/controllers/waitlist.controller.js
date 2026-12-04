
const service = require(
  "../services/waitlist.service"
);

const asyncHandler = require(
  "../utils/asyncHandler"
);

// JOIN WAITLIST
exports.joinWaitlist = asyncHandler(
  async (req, res) => {
    const entry = await service.joinWaitlist(
      req.user.id,
      req.body
    );

    res.status(201).json({
      status: "success",
      data: { entry },
      message: "Added to waitlist successfully"
    });
  }
);

// GET MY WAITLIST
exports.myWaitlist = asyncHandler(
  async (req, res) => {
    const entries = await service.getMyWaitlist(
      req.user.id
    );

    res.status(200).json({
      status: "success",
      data: {
        entries,
        count: entries.length
      },
      message: "Waitlist fetched successfully"
    });
  }
);

// CANCEL WAITLIST
exports.cancelWaitlist = asyncHandler(
  async (req, res) => {
    const entry = await service.cancelWaitlist(
      req.params.id,
      req.user.id
    );

    res.status(200).json({
      status: "success",
      data: { entry },
      message: "Waitlist request cancelled"
    });
  }
);
