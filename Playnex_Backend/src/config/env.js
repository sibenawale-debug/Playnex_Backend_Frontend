require("dotenv").config();

const PORT = Number(process.env.PORT) || 8080;
const DATABASE_URL = process.env.DATABASE_URL;
const JWT_SECRET = process.env.JWT_SECRET;

if (!DATABASE_URL) {
  throw new Error("DATABASE_URL is missing");
}

if (!JWT_SECRET || JWT_SECRET.length < 32) {
  throw new Error("Set a strong JWT_SECRET in .env");
}

module.exports = {
  PORT,
  DATABASE_URL,
  JWT_SECRET
};