
const service = require("../services/report.service");
const asyncHandler = require("../utils/asyncHandler");

exports.dashboard = asyncHandler(async (req, res) => {
  const result = await service.getDashboard(
    req.reportFilters
  );

  res.json({
    status: "success",
    data: result,
    message: "Owner dashboard fetched"
  });
});

exports.dailyRevenue = asyncHandler(
  async (req, res) => {
    const result = await service.getDailyRevenue(
      req.reportFilters
    );

    res.json({
      status: "success",
      data: result,
      message: "Revenue report fetched"
    });
  }
);

exports.deviceUsage = asyncHandler(
  async (req, res) => {
    const result = await service.getDeviceUsage(
      req.reportFilters
    );

    res.json({
      status: "success",
      data: result,
      message: "Device usage report fetched"
    });
  }
);

// CSV export
exports.revenueCsv = asyncHandler(
  async (req, res) => {
    const result = await service.getDailyRevenue(
      req.reportFilters
    );

    const lines = [
      "Date,Deposit NPR,Balance NPR,Total NPR,Transactions"
    ];

    for (const row of result.rows) {
      lines.push([
        row.day,
        row.deposit,
        row.balance,
        row.total,
        row.transactions
      ].join(","));
    }

    res.setHeader(
      "Content-Disposition",
      'attachment; filename="playnex-revenue.csv"'
    );

    res.type("text/csv; charset=utf-8");
    res.send(lines.join("\n") + "\n");
  }
);
