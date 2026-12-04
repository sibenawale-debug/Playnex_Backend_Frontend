const MINUTE = 60 * 1000;

const minutesFromHHMM = (value) => {
  const [hours, minutes] = value.split(":").map(Number);
  return hours * 60 + minutes;
};

const getLocalMinutes = (date, timeZone = "Asia/Kathmandu") => {
  const formatter = new Intl.DateTimeFormat("en-GB", {
    timeZone,
    hour: "2-digit",
    minute: "2-digit",
    hourCycle: "h23"
  });

  const parts = formatter.formatToParts(date);

  const hour = Number(
    parts.find((p) => p.type === "hour").value
  );

  const minute = Number(
    parts.find((p) => p.type === "minute").value
  );

  return hour * 60 + minute;
};

module.exports = {
  MINUTE,
  minutesFromHHMM,
  getLocalMinutes
};