
const httpError = require("./httpError");

const {
  MINUTE,
  minutesFromHHMM,
  getLocalMinutes
} = require("./time");

const parseBookingWindow = ({ startAt, endAt }) => {
  const start = new Date(startAt);
  const end = new Date(endAt);

  if (
    Number.isNaN(start.getTime()) ||
    Number.isNaN(end.getTime())
  ) {
    throw httpError(400, "Invalid booking date or time");
  }

  const durationMinutes =
    (end.getTime() - start.getTime()) / MINUTE;

  if (
    !Number.isInteger(durationMinutes) ||
    durationMinutes < 60 ||
    durationMinutes > 480 ||
    start.getTime() % MINUTE !== 0 ||
    end.getTime() % MINUTE !== 0
  ) {
    throw httpError(
      400,
      "Bookings must last 60–480 whole minutes"
    );
  }

  if (start <= new Date()) {
    throw httpError(
      400,
      "Booking start time must be in the future"
    );
  }

  return { start, end, durationMinutes };
};

const assertOpeningHours = (
  start,
  durationMinutes,
  settings
) => {
  const opening = minutesFromHHMM(settings.openingTime);
  const closing = minutesFromHHMM(settings.closingTime);

  const localStart = getLocalMinutes(
    start,
    settings.timezone
  );

  if (
    localStart < opening ||
    localStart + durationMinutes > closing
  ) {
    throw httpError(
      400,
      "Booking is outside Playnex opening hours"
    );
  }
};

module.exports = {
  parseBookingWindow,
  assertOpeningHours
};
