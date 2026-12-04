
const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");

// =====================================
// 1. GET ALL DEVICES
// =====================================
const getAll = async () => {
  return await prisma.seat.findMany({
    orderBy: {
      code: "asc"
    }
  });
};

// =====================================
// 2. GET DEVICE BY ID
// =====================================
const getById = async (id) => {
  const seat = await prisma.seat.findUnique({
    where: { id }
  });

  if (!seat) {
    throw httpError(404, "Device not found");
  }

  return seat;
};

// =====================================
// 3. CREATE DEVICE
// =====================================
const create = async (data) => {
  try {
    const seat = await prisma.seat.create({
      data: {
        code: data.code,
        type: data.type,
        status: data.status || "ACTIVE",
        ratePerHour: data.ratePerHour,
        description: data.description ?? null
      }
    });

    return seat;

  } catch (error) {
    if (error.code === "P2002") {
      throw httpError(
        409,
        "Device code already exists"
      );
    }

    console.error("Create device error:", error);
    throw error;
  }
};

// =====================================
// 4. UPDATE DEVICE
// =====================================
const update = async (id, data) => {
  await getById(id);

  try {
    const updatedSeat = await prisma.seat.update({
      where: { id },
      data
    });

    return updatedSeat;

  } catch (error) {
    if (error.code === "P2002") {
      throw httpError(
        409,
        "Device code already exists"
      );
    }

    if (error.code === "P2025") {
      throw httpError(404, "Device not found");
    }

    console.error("Update device error:", error);
    throw error;
  }
};

// =====================================
// 5. CHANGE DEVICE STATUS
// =====================================
const changeStatus = async (id, status, userRole) => {
  console.log("========== DEVICE STATUS UPDATE ==========");
  console.log("Device ID:", id);
  console.log("Requested Status:", status);
  console.log("User Role:", userRole);

  // Validate status
  const allowedStatuses = [
    "ACTIVE",
    "MAINTENANCE",
    "INACTIVE"
  ];

  if (!allowedStatuses.includes(status)) {
    throw httpError(
      400,
      "Invalid device status"
    );
  }

  // Check user permission
  if (!["OWNER", "STAFF"].includes(userRole)) {
    throw httpError(
      403,
      "Only owner or staff can change device status"
    );
  }

  // Check device existence
  const seat = await getById(id);

  console.log("Device found:", seat.code);
  console.log("Current status:", seat.status);

  // Only owner can activate or deactivate
  // devices marked INACTIVE.
  if (
    userRole !== "OWNER" &&
    (
      status === "INACTIVE" ||
      seat.status === "INACTIVE"
    )
  ) {
    throw httpError(
      403,
      "Only the owner can activate or deactivate devices"
    );
  }

  try {
    const updatedSeat = await prisma.seat.update({
      where: {
        id: id
      },
      data: {
        status: status
      }
    });

    console.log("Device updated successfully!");
    console.log("New status:", updatedSeat.status);
    console.log("==========================================");

    return updatedSeat;

  } catch (error) {
    console.error("========== DEVICE UPDATE ERROR ==========");
    console.error("Error code:", error.code);
    console.error("Error message:", error.message);
    console.error("=========================================");

    if (error.code === "P2025") {
      throw httpError(404, "Device not found");
    }

    throw error;
  }
};

// =====================================
// 6. DISABLE DEVICE (SOFT DELETE)
// =====================================
const disable = async (id) => {
  await getById(id);

  try {
    const seat = await prisma.seat.update({
      where: { id },
      data: {
        status: "INACTIVE"
      }
    });

    return seat;

  } catch (error) {
    if (error.code === "P2025") {
      throw httpError(404, "Device not found");
    }

    console.error("Disable device error:", error);
    throw error;
  }
};

// =====================================
// EXPORT ALL SERVICES
// =====================================
module.exports = {
  getAll,
  getById,
  create,
  update,
  changeStatus,
  disable
};
