
const crypto = require("node:crypto");
const fs = require("node:fs/promises");
const path = require("node:path");
const sharp = require("sharp");

const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");

const { profileSelect } = require(
  "./profile.service"
);

const uploadDirectory = path.resolve(
  process.cwd(),
  "uploads",
  "profiles"
);

function isSupportedImage(buffer) {
  const jpeg =
    buffer.length >= 3 &&
    buffer[0] === 0xff &&
    buffer[1] === 0xd8 &&
    buffer[2] === 0xff;

  const png =
    buffer.length >= 8 &&
    buffer.subarray(0, 8).equals(
      Buffer.from([
        137, 80, 78, 71, 13, 10, 26, 10
      ])
    );

  const webp =
    buffer.length >= 12 &&
    buffer.toString("ascii", 0, 4) === "RIFF" &&
    buffer.toString("ascii", 8, 12) === "WEBP";

  return jpeg || png || webp;
}

// ==========================================
// UPLOAD PROFILE PHOTO
// ==========================================
async function uploadProfilePhoto(userId, file) {
  if (!file) {
    throw httpError(
      400,
      "Please select a profile photo"
    );
  }

  if (!isSupportedImage(file.buffer)) {
    throw httpError(
      400,
      "Only JPG, PNG and WebP images are supported"
    );
  }

  const user = await prisma.user.findUnique({
    where: { id: userId },
    select: {
      profilePhotoUrl: true
    }
  });

  if (!user) {
    throw httpError(404, "User not found");
  }

  let image;

  try {
    image = await sharp(
      file.buffer,
      {
        limitInputPixels: 16000000,
        failOn: "error"
      }
    )
      .rotate()
      .resize(512, 512, {
        fit: "cover",
        position: "centre"
      })
      .webp({
        quality: 80
      })
      .toBuffer();
  } catch {
    throw httpError(
      400,
      "Invalid or unsupported image file"
    );
  }

  await fs.mkdir(uploadDirectory, {
    recursive: true
  });

  const filename =
    `${crypto.randomUUID()}.webp`;

  const absolutePath = path.join(
    uploadDirectory,
    filename
  );

  const profilePhotoUrl =
    `/uploads/profiles/${filename}`;

  await fs.writeFile(
    absolutePath,
    image,
    { flag: "wx" }
  );

  let updated;

  try {
    updated = await prisma.user.update({
      where: { id: userId },
      data: { profilePhotoUrl },
      select: profileSelect
    });
  } catch (error) {
    await fs.unlink(absolutePath).catch(() => {});
    throw error;
  }

  // Remove the previous locally stored photo.
  const previous = user.profilePhotoUrl;

  if (
    previous &&
    /^\/uploads\/profiles\/[a-f0-9-]+\.webp$/.test(
      previous
    )
  ) {
    const oldPath = path.join(
      uploadDirectory,
      path.basename(previous)
    );

    await fs.unlink(oldPath).catch(() => {});
  }

  return updated;
}

module.exports = {
  uploadProfilePhoto
};
