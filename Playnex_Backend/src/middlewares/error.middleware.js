
const {
  Prisma
} = require("@prisma/client");

function errorHandler(err, req, res, next) {
  if (res.headersSent) {
    return next(err);
  }

  // Prisma unique key violation
  if (
    err instanceof Prisma.PrismaClientKnownRequestError
  ) {
    if (err.code === "P2002") {
      return res.status(409).json({
        status: "error",
        data: null,
        message: "A duplicate record already exists"
      });
    }

    if (err.code === "P2025") {
      return res.status(404).json({
        status: "error",
        data: null,
        message: "Record not found"
      });
    }

    if (err.code === "P2003") {
      return res.status(409).json({
        status: "error",
        data: null,
        message: "Related record constraint failed"
      });
    }

    // PostgreSQL exclusion constraint conflict,
    // including conflicts from raw SQL.
    if (
      err.meta?.code === "23P01" ||
      err.code === "23P01"
    ) {
      return res.status(409).json({
        status: "error",
        data: null,
        message:
          "One or more seats are already reserved"
      });
    }
  }

  const status =
    Number(err.statusCode || err.status) || 500;

  const safeStatus =
    status >= 400 && status <= 599
      ? status
      : 500;

  if (safeStatus >= 500) {
    console.error("[PLAYNEX ERROR]", err);
  }

  res.status(safeStatus).json({
    status: "error",
    data: null,
    message:
      safeStatus >= 500
        ? "Internal server error"
        : err.message || "Request failed"
  });
}

module.exports = errorHandler;
