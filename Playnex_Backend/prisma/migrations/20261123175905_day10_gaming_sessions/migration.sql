-- CreateEnum
CREATE TYPE "SessionStatus" AS ENUM ('RUNNING', 'COMPLETED');

-- CreateTable
CREATE TABLE "GamingSession" (
    "id" TEXT NOT NULL,
    "bookingId" TEXT NOT NULL,
    "status" "SessionStatus" NOT NULL DEFAULT 'RUNNING',
    "startedAt" TIMESTAMPTZ(3) NOT NULL,
    "endedAt" TIMESTAMPTZ(3),
    "bookedMinutes" INTEGER NOT NULL,
    "billedMinutes" INTEGER,
    "totalCharge" DECIMAL(10,2),
    "depositApplied" DECIMAL(10,2) NOT NULL DEFAULT 0,
    "balanceDue" DECIMAL(10,2),
    "creditAmount" DECIMAL(10,2) NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "GamingSession_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "GamingSessionLine" (
    "id" TEXT NOT NULL,
    "sessionId" TEXT NOT NULL,
    "seatId" TEXT NOT NULL,
    "seatCode" TEXT NOT NULL,
    "seatType" "SeatType" NOT NULL,
    "baseRatePerHour" DECIMAL(10,2) NOT NULL,
    "bookedAmount" DECIMAL(10,2) NOT NULL,
    "charge" DECIMAL(10,2) NOT NULL DEFAULT 0,

    CONSTRAINT "GamingSessionLine_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "GamingSession_bookingId_key" ON "GamingSession"("bookingId");

-- CreateIndex
CREATE INDEX "GamingSession_status_startedAt_idx" ON "GamingSession"("status", "startedAt");

-- CreateIndex
CREATE UNIQUE INDEX "GamingSessionLine_sessionId_seatId_key" ON "GamingSessionLine"("sessionId", "seatId");

-- AddForeignKey
ALTER TABLE "GamingSession" ADD CONSTRAINT "GamingSession_bookingId_fkey" FOREIGN KEY ("bookingId") REFERENCES "Booking"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "GamingSessionLine" ADD CONSTRAINT "GamingSessionLine_sessionId_fkey" FOREIGN KEY ("sessionId") REFERENCES "GamingSession"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
