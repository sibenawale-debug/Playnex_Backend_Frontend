const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");

const getSettings = async () => {
  const settings = await prisma.settings.findUnique({
    where: { id: 1 }
  });

  if (!settings) {
    throw httpError(
      404,
      "Settings not found. Run the seed script first."
    );
  }

  return settings;
};

const updateSettings = async (data) => {
  const current = await getSettings();

  const openingTime =
    data.openingTime ?? current.openingTime;

  const closingTime =
    data.closingTime ?? current.closingTime;

  if (openingTime >= closingTime) {
    throw httpError(
      400,
      "Opening time must be earlier than closing time"
    );
  }

  return prisma.settings.update({
    where: { id: 1 },
    data
  });
};

module.exports = {
  getSettings,
  updateSettings
};