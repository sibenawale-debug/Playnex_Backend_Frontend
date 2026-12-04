
const { Prisma } = require("@prisma/client");

const prisma = require("../config/prisma");
const httpError = require("../utils/httpError");

const {
  parseBookingWindow,
  assertOpeningHours
} = require("../utils/bookingTime");

const txOptions = {
  maxWait: 10000,
  timeout: 30000
};

async function lockSeats(tx, seatIds) {
  const ids = [...new Set(seatIds)].sort();

  if (!ids.length) {
    throw httpError(400, "At least one seat is required");
  }

  await tx.$queryRaw(
    Prisma.sql`
      SELECT "id"
      FROM "Seat"
      WHERE "id" IN (${Prisma.join(ids)})
      ORDER BY "id"
      FOR UPDATE
    `
  );
}

async function lockTournament(tx, id) {
  await tx.$queryRaw`
    SELECT "id"
    FROM "Tournament"
    WHERE "id" = ${id}
    FOR UPDATE
  `;
}

// ==========================================
// CREATE TOURNAMENT
// ==========================================
async function createTournament(actorId, body) {
  const { start, end, durationMinutes } =
    parseBookingWindow(body);

  const registrationClosesAt =
    new Date(body.registrationClosesAt);

  if (
    !Number.isFinite(registrationClosesAt.getTime()) ||
    registrationClosesAt <= new Date() ||
    registrationClosesAt > start
  ) {
    throw httpError(
      400,
      "Registration deadline must be in the future and no later than the tournament start"
    );
  }

  const seatIds = [...body.seatIds].sort();

  const settings = await prisma.settings.findUnique({
    where: { id: 1 }
  });

  if (!settings) {
    throw httpError(500, "Booking settings missing");
  }

  assertOpeningHours(start, durationMinutes, settings);

  return prisma.$transaction(async tx => {
    await lockSeats(tx, seatIds);

    const seats = await tx.seat.findMany({
      where: {
        id: { in: seatIds },
        status: "ACTIVE"
      }
    });

    if (seats.length !== seatIds.length) {
      throw httpError(
        409,
        "All tournament seats must exist and be ACTIVE"
      );
    }

    const conflict = await tx.seatReservation.findFirst({
      where: {
        seatId: { in: seatIds },
        active: true,
        startAt: { lt: end },
        endAt: { gt: start }
      }
    });

    if (conflict) {
      throw httpError(
        409,
        "Tournament conflicts with an existing reservation"
      );
    }

    const tournament = await tx.tournament.create({
      data: {
        title: body.title.trim(),
        description: body.description || null,
        startAt: start,
        endAt: end,
        registrationClosesAt,
        maxParticipants: body.maxParticipants,
        seatIds,
        createdById: actorId,
        status: "OPEN"
      }
    });

    await tx.seatReservation.createMany({
      data: seatIds.map(seatId => ({
        seatId,
        tournamentId: tournament.id,
        startAt: start,
        endAt: end,
        active: true
      }))
    });

    return tournament;
  }, txOptions);
}

// ==========================================
// LIST TOURNAMENTS
// ==========================================
async function listTournaments(filters) {
  const page = Number(filters.page || 1);
  const limit = Number(filters.limit || 10);

  const where = {};

  if (filters.status) {
    where.status = filters.status;
  }

  const [items, total] = await prisma.$transaction([
    prisma.tournament.findMany({
      where,
      orderBy: { startAt: "asc" },
      skip: (page - 1) * limit,
      take: limit
    }),
    prisma.tournament.count({ where })
  ]);

  const counts = await prisma.tournamentEntry.groupBy({
    by: ["tournamentId"],
    where: {
      tournamentId: {
        in: items.map(t => t.id)
      },
      status: "REGISTERED"
    },
    _count: { _all: true }
  });

  const countMap = new Map(
    counts.map(c => [
      c.tournamentId,
      c._count._all
    ])
  );

  return {
    tournaments: items.map(t => ({
      ...t,
      registeredCount: countMap.get(t.id) || 0
    })),
    pagination: {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit)
    }
  };
}

// ==========================================
// TOURNAMENT DETAILS
// ==========================================
async function getTournament(id) {
  const tournament = await prisma.tournament.findUnique({
    where: { id },
    include: {
      reservations: {
        select: {
          active: true,
          seat: {
            select: {
              code: true,
              type: true
            }
          }
        }
      }
    }
  });

  if (!tournament) {
    throw httpError(404, "Tournament not found");
  }

  const registeredCount =
    await prisma.tournamentEntry.count({
      where: {
        tournamentId: id,
        status: "REGISTERED"
      }
    });

  return {
    ...tournament,
    registeredCount,
    placesRemaining: Math.max(
      0,
      tournament.maxParticipants - registeredCount
    )
  };
}

// ==========================================
// REGISTER GAMER
// ==========================================
async function register(id, userId) {
  return prisma.$transaction(async tx => {
    await lockTournament(tx, id);

    const tournament = await tx.tournament.findUnique({
      where: { id }
    });

    if (!tournament) {
      throw httpError(404, "Tournament not found");
    }

    const now = new Date();

    if (
      tournament.status !== "OPEN" ||
      tournament.registrationClosesAt <= now ||
      tournament.startAt <= now
    ) {
      throw httpError(
        409,
        "Tournament registration is closed"
      );
    }

    const existing = await tx.tournamentEntry.findUnique({
      where: {
        tournamentId_userId: {
          tournamentId: id,
          userId
        }
      }
    });

    if (existing?.status === "REGISTERED") {
      throw httpError(
        409,
        "You are already registered"
      );
    }

    const count = await tx.tournamentEntry.count({
      where: {
        tournamentId: id,
        status: "REGISTERED"
      }
    });

    if (count >= tournament.maxParticipants) {
      throw httpError(
        409,
        "Tournament registration is full"
      );
    }

    if (existing) {
      return tx.tournamentEntry.update({
        where: { id: existing.id },
        data: {
          status: "REGISTERED",
          joinedAt: now
        }
      });
    }

    return tx.tournamentEntry.create({
      data: {
        tournamentId: id,
        userId,
        status: "REGISTERED"
      }
    });
  }, txOptions);
}

// ==========================================
// CANCEL MY REGISTRATION
// ==========================================
async function withdraw(id, userId) {
  return prisma.$transaction(async tx => {
    await lockTournament(tx, id);

    const tournament = await tx.tournament.findUnique({
      where: { id }
    });

    if (
      !tournament ||
      tournament.status !== "OPEN" ||
      tournament.registrationClosesAt <= new Date()
    ) {
      throw httpError(
        409,
        "Registration cancellation is closed"
      );
    }

    const changed = await tx.tournamentEntry.updateMany({
      where: {
        tournamentId: id,
        userId,
        status: "REGISTERED"
      },
      data: { status: "CANCELLED" }
    });

    if (!changed.count) {
      throw httpError(
        404,
        "Active registration not found"
      );
    }

    return { cancelled: true };
  }, txOptions);
}

// ==========================================
// GAMER'S REGISTERED TOURNAMENTS
// ==========================================
async function myTournaments(userId) {
  return prisma.tournamentEntry.findMany({
    where: { userId },
    include: {
      tournament: {
        select: {
          id: true,
          title: true,
          status: true,
          startAt: true,
          endAt: true
        }
      }
    },
    orderBy: { joinedAt: "desc" },
    take: 100
  });
}

// ==========================================
// CHANGE TOURNAMENT STATUS
// ==========================================
async function changeStatus(id, action) {
  if (!["close", "complete", "cancel"].includes(action)) {
    throw httpError(400, "Invalid tournament action");
  }

  return prisma.$transaction(async tx => {
    const snapshot = await tx.tournament.findUnique({
      where: { id }
    });

    if (!snapshot) {
      throw httpError(404, "Tournament not found");
    }

    if (action !== "close") {
      await lockSeats(tx, snapshot.seatIds);
    }

    await lockTournament(tx, id);

    const tournament = await tx.tournament.findUnique({
      where: { id }
    });

    if (["COMPLETED", "CANCELLED"].includes(
      tournament.status
    )) {
      throw httpError(
        409,
        "Tournament is already finalized"
      );
    }

    let newStatus;

    if (action === "close") {
      if (tournament.status !== "OPEN") {
        throw httpError(
          409,
          "Registration is already closed"
        );
      }

      newStatus = "CLOSED";
    } else if (action === "complete") {
      if (new Date() < tournament.endAt) {
        throw httpError(
          409,
          "Tournament has not finished yet"
        );
      }

      newStatus = "COMPLETED";
    } else {
      newStatus = "CANCELLED";
    }

    const updated = await tx.tournament.update({
      where: { id },
      data: { status: newStatus }
    });

    if (newStatus !== "CLOSED") {
      await tx.seatReservation.updateMany({
        where: {
          tournamentId: id,
          active: true
        },
        data: { active: false }
      });
    }

    // Inform registered gamers of relevant changes.
    const participants = await tx.tournamentEntry.findMany({
      where: {
        tournamentId: id,
        status: "REGISTERED"
      },
      select: { userId: true }
    });

    if (participants.length) {
      await tx.notification.createMany({
        data: participants.map(p => ({
          userId: p.userId,
          type: "TOURNAMENT_UPDATE",
          title: "Tournament update",
          message:
            `${tournament.title}: status changed to ${newStatus}.`,
          dedupeKey: `tournament:${id}:${newStatus}:${p.userId}`
        })),
        skipDuplicates: true
      });
    }

    return updated;
  }, txOptions);
}

module.exports = {
  createTournament,
  listTournaments,
  getTournament,
  register,
  withdraw,
  myTournaments,
  changeStatus
};
