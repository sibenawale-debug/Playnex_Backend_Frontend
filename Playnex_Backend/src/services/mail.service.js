
const nodemailer = require("nodemailer");

function mailConfigured() {
  return Boolean(
    process.env.SMTP_HOST &&
    process.env.SMTP_USER &&
    process.env.SMTP_PASS &&
    process.env.SMTP_FROM &&
    process.env.PASSWORD_RESET_URL
  );
}

async function sendPasswordResetEmail(email, token) {
  if (!mailConfigured()) {
    throw new Error("SMTP is not configured");
  }

  const port = Number(
    process.env.SMTP_PORT || 587
  );

  const transporter = nodemailer.createTransport({
    host: process.env.SMTP_HOST,
    port,
    secure: port === 465,
    requireTLS: port === 587,

    auth: {
      user: process.env.SMTP_USER,
      pass: process.env.SMTP_PASS
    },

    connectionTimeout: 10000,
    greetingTimeout: 10000,
    socketTimeout: 10000
  });

  const resetUrl = new URL(
    process.env.PASSWORD_RESET_URL
  );

  resetUrl.searchParams.set("token", token);

  await transporter.sendMail({
    from: process.env.SMTP_FROM,
    to: email,
    subject: "Playnex Password Reset",

    text: [
      "You requested a password reset for Playnex.",
      "",
      "Use this link to reset your password:",
      resetUrl.toString(),
      "",
      "This link expires in 15 minutes.",
      "If you did not request this change, ignore this email.",
      "",
      "Playnex"
    ].join("\n")
  });
}

module.exports = {
  mailConfigured,
  sendPasswordResetEmail
};
