const { Pool } = require("pg");
const { DATABASE_URL } = require("./env");

const pool = new Pool({
  connectionString: DATABASE_URL
});

const connectDB = async () => {
  const client = await pool.connect();

  try {
    await client.query("SELECT 1");
    console.log("PostgreSQL Connected Successfully");
  } finally {
    client.release();
  }
};

module.exports = {
  pool,
  connectDB
};