
const prisma = require("../config/prisma");
const bcrypt = require("bcryptjs");
const jwt = require("jsonwebtoken");
const { JWT_SECRET } = require("../config/env");

const publicUser = (user) => ({
  id: user.id,
  name: user.name,
  email: user.email,
  role: user.role
});

const httpError = (statusCode, message) => {
  const error = new Error(message);
  error.statusCode = statusCode;
  return error;
};

// Create gamer or staff account
const createAccount = async ({
  name,
  email,
  password,
  role = "GAMER"
}) => {
  const passwordHash = await bcrypt.hash(password, 12);

  try {
    const user = await prisma.user.create({
      data: {
        name,
        email,
        passwordHash,
        role
      }
    });

    return publicUser(user);
  } catch (error) {
    if (error.code === "P2002") {
      throw httpError(409, "Email already registered");
    }
    throw error;
  }
};

// Login
const loginAccount = async ({ email, password }) => {
  const user = await prisma.user.findUnique({
    where: { email }
  });

  const passwordValid = user
    ? await bcrypt.compare(password, user.passwordHash)
    : false;

  if (!passwordValid) {
    throw httpError(401, "Invalid email or password");
  }

  const token = jwt.sign(
    { sub: user.id },
    JWT_SECRET,
    {
      expiresIn: "1d",
      algorithm: "HS256"
    }
  );

  return {
    token,
    user: publicUser(user)
  };
};

module.exports = {
  createAccount,
  loginAccount
};
