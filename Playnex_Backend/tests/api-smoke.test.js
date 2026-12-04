
const test = require("node:test");
const assert = require("node:assert/strict");

const BASE_URL =
  process.env.TEST_BASE_URL ||
  "http://localhost:8080";

const enabled =
  process.env.RUN_HTTP_TESTS === "true";

const httpTest = enabled ? test : test.skip;

httpTest("Health API returns 200", async () => {
  const response = await fetch(
    `${BASE_URL}/api/health`
  );

  assert.equal(response.status, 200);

  const body = await response.json();

  assert.equal(body.status, "success");
});

httpTest(
  "Protected booking API rejects missing JWT",
  async () => {
    const response = await fetch(
      `${BASE_URL}/api/bookings/my`
    );

    assert.equal(response.status, 401);
  }
);

httpTest(
  "Session API rejects missing JWT",
  async () => {
    const response = await fetch(
      `${BASE_URL}/api/sessions/active`
    );

    assert.equal(response.status, 401);
  }
);

httpTest(
  "Owner dashboard rejects missing JWT",
  async () => {
    const response = await fetch(
      `${BASE_URL}/api/admin/dashboard`
    );

    assert.equal(response.status, 401);
  }
);
