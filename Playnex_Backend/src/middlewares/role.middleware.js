const allowRoles = (...roles) => {
  return (req, res, next) => {
    if (!req.user || !roles.includes(req.user.role)) {
      return res.status(403).json({
        status: "error",
        data: null,
        message: "Access denied"
      });
    }

    next();
  };
};

module.exports = allowRoles;