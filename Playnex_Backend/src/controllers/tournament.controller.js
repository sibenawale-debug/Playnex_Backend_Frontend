
const service = require("../services/tournament.service");
const asyncHandler = require("../utils/asyncHandler");

exports.create = asyncHandler(async (req, res) => {
  const tournament = await service.createTournament(
    req.user.id,
    req.body
  );

  res.status(201).json({
    status: "success",
    data: { tournament },
    message: "Tournament created"
  });
});

exports.list = asyncHandler(async (req, res) => {
  res.json({
    status: "success",
    data: await service.listTournaments(
      req.tournamentFilters
    )
  });
});

exports.details = asyncHandler(async (req, res) => {
  res.json({
    status: "success",
    data: {
      tournament: await service.getTournament(
        req.params.id
      )
    }
  });
});

exports.register = asyncHandler(async (req, res) => {
  const entry = await service.register(
    req.params.id,
    req.user.id
  );

  res.status(201).json({
    status: "success",
    data: { entry },
    message: "Tournament registration successful"
  });
});

exports.withdraw = asyncHandler(async (req, res) => {
  const result = await service.withdraw(
    req.params.id,
    req.user.id
  );

  res.json({
    status: "success",
    data: result,
    message: "Registration cancelled"
  });
});

exports.my = asyncHandler(async (req, res) => {
  const entries = await service.myTournaments(
    req.user.id
  );

  res.json({
    status: "success",
    data: { entries }
  });
});

exports.close = asyncHandler(async (req, res) => {
  res.json({
    status: "success",
    data: {
      tournament: await service.changeStatus(
        req.params.id,
        "close"
      )
    }
  });
});

exports.complete = asyncHandler(async (req, res) => {
  res.json({
    status: "success",
    data: {
      tournament: await service.changeStatus(
        req.params.id,
        "complete"
      )
    }
  });
});

exports.cancel = asyncHandler(async (req, res) => {
  res.json({
    status: "success",
    data: {
      tournament: await service.changeStatus(
        req.params.id,
        "cancel"
      )
    }
  });
});
