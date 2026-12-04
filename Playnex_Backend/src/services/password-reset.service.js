
const crypto = require("node:crypto");
const bcrypt = require("bcrypt");

const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");

const {
  mailConfigured,
  sendPasswordResetEmail
} = require("./mail.service");

const RESET_TOKEN_LIFETIME_MS =
  15 * 60 * 1000;

function hashToken(token) {
  return crypto
    .createHash("sha256")
    .update(token)
    .digest("hex");
}

function validatePassword(password) {
  if (
    typeof password !== "string" ||
    password.length < 12 ||
    Buffer.byteLength(password, "utf8") > 72
  ) {
    throw httpError(
      400,
      "Password must be at least 12 characters and at most 72 UTF-8 bytes"
    );
  }
}

// ==========================================
// REQUEST PASSWORD RESET
// ==========================================
async function requestPasswordReset(email) {
  if (!mailConfigured()) {
    throw httpError(
      503,
      "Password recovery email is not configured"
    );
  }

  const normalizedEmail =
    email.trim().toLowerCase();

  const user = await prisma.user.findUnique({
    where: {
      email: normalizedEmail
    },
    select: {
      id: true,
      email: true
    }
  });

  // Never reveal whether the email exists.
  if (!user) {
    return;
  }

  const token = crypto
    .randomBytes(32)
    .toString("hex");

  const tokenHash = hashToken(token);

  const expiresAt = new Date(
    Date.now() + RESET_TOKEN_LIFETIME_MS
  );

  // Invalidate previous password-reset tokens.
  await prisma.$transaction([
    prisma.passwordResetToken.deleteMany({
      where: {
        userId: user.id
      }
    }),

    prisma.passwordResetToken.create({
      data: {
        userId: user.id,
        tokenHash,
        expiresAt
      }
    })
  ]);

  try {
    await sendPasswordResetEmail(
      user.email,
      token
    );
  } catch (error) {
    // Revoke the token if delivery failed.
    await prisma.passwordResetToken.deleteMany({
      where: { tokenHash }
    });

    console.error(
      "[PASSWORD RESET EMAIL ERROR]",
      error.message
    );

    // Return the same public response so this
    // endpoint does not reveal account existence.
  }
}

// ==========================================
// RESET PASSWORD WITH EMAIL TOKEN
// ==========================================
async function resetPassword(token, newPassword) {
  validatePassword(newPassword);

  if (
    typeof token !== "string" ||
    !/^[a-f0-9]{64}$/.test(token)
  ) {
    throw httpError(
      400,
      "Invalid or expired reset token"
    );
  }

  const tokenHash = hashToken(token);

  const record = await prisma.passwordResetToken.findUnique({
    where: { tokenHash }
  });

  if (
    !record ||
    record.usedAt ||
    record.expiresAt <= new Date()
  ) {
    throw httpError(
      400,
      "Invalid or expired reset token"
    );
  }

  const passwordHash = await bcrypt.hash(
    newPassword,
    12
  );

  await prisma.$transaction(async tx => {
    const now = new Date();

    // Atomic update prevents using the same
    // reset token in concurrent requests.
    const used = await tx.passwordResetToken.updateMany({
      where: {
        id: record.id,
        usedAt: null,
        expiresAt: {
          gt: now
        }
      },
      data: {
        usedAt: now
      }
    });

    if (used.count !== 1) {
      throw httpError(
        400,
        "Invalid or expired reset token"
      );
    }

    await tx.user.update({
      where: {
        id: record.userId
      },
      data: {
        passwordHash
      }
    });

    // Revoke all other reset links.
    await tx.passwordResetToken.deleteMany({
      where: {
        userId: record.userId,
        id: {
          not: record.id
        }
      }
    });
  });

  return {
    message:
      "Password updated. You can now log in."
  };
}

module.exports = {
  requestPasswordReset,
  resetPassword,
  validatePassword
};
