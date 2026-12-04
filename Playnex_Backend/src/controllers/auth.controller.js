
const authService = require("../services/auth.service");

const asyncHandler = (fn) => (req, res, next) => {
  Promise.resolve(fn(req, res, next)).catch(next);
};

// Gamer registration
exports.register = asyncHandler(async (req, res) => {
  const user = await authService.createAccount({
    ...req.body,
    role: "GAMER"
  });

  res.status(201).json({
    status: "success",
    data: { user },
    message: "Registration successful"
  });
});

// Login
exports.login = asyncHandler(async (req, res) => {
  const result = await authService.loginAccount(req.body);

  res.status(200).json({
    status: "success",
    data: result,
    message: "Login successful"
  });
});

// Current user
exports.me = asyncHandler(async (req, res) => {
  res.status(200).json({
    status: "success",
    data: { user: req.user },
    message: "Profile fetched successfully"
  });
});

// Owner creates staff
exports.createStaff = asyncHandler(async (req, res) => {
  const user = await authService.createAccount({
    ...req.body,
    role: "STAFF"
  });

  res.status(201).json({
    status: "success",
    data: { user },
    message: "Staff created successfully"
  });
});
