
const bcrypt = require("bcrypt");

const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");

const {
  validatePassword
} = require("./password-reset.service");

const profileSelect = {
  id: true,
  name: true,
  email: true,
  role: true,
  profilePhotoUrl: true,
  createdAt: true,
  updatedAt: true
};

// ==========================================
// GET USER PROFILE
// ==========================================
async function getProfile(userId) {
  const user = await prisma.user.findUnique({
    where: { id: userId },
    select: profileSelect
  });

  if (!user) {
    throw httpError(404, "User not found");
  }

  return user;
}

// ==========================================
// UPDATE USER NAME
// ==========================================
async function updateProfile(userId, data) {
  return prisma.user.update({
    where: { id: userId },
    data: {
      name: data.name.trim()
    },
    select: profileSelect
  });
}

// ==========================================
// CHANGE PASSWORD
// ==========================================
async function changePassword(
  userId,
  currentPassword,
  newPassword
) {
  validatePassword(newPassword);

  const user = await prisma.user.findUnique({
    where: { id: userId },
    select: {
      id: true,
      passwordHash: true
    }
  });

  if (!user) {
    throw httpError(404, "User not found");
  }

  const valid = await bcrypt.compare(
    currentPassword,
    user.passwordHash
  );

  if (!valid) {
    throw httpError(
      400,
      "Current password is incorrect"
    );
  }

  const same = await bcrypt.compare(
    newPassword,
    user.passwordHash
  );

  if (same) {
    throw httpError(
      400,
      "New password must be different"
    );
  }

  const passwordHash = await bcrypt.hash(
    newPassword,
    12
  );

  await prisma.$transaction([
    prisma.user.update({
      where: { id: userId },
      data: { passwordHash }
    }),

    prisma.passwordResetToken.deleteMany({
      where: { userId }
    })
  ]);

  return {
    message: "Password changed successfully"
  };
}

module.exports = {
  getProfile,
  updateProfile,
  changePassword,
  profileSelect
};
