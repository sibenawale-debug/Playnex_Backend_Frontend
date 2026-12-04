-- CreateEnum
CREATE TYPE "BookingStatus" AS ENUM ('PENDING_DEPOSIT', 'CONFIRMED', 'CHECKED_IN', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED', 'EXPIRED', 'NO_SHOW');

-- CreateTable
CREATE TABLE "Booking" (
    "id" TEXT NOT NULL,
    "gamerId" TEXT NOT NULL,
    "status" "BookingStatus" NOT NULL DEFAULT 'PENDING_DEPOSIT',
    "startAt" TIMESTAMPTZ(3) NOT NULL,
    "endAt" TIMESTAMPTZ(3) NOT NULL,
    "totalAmount" DECIMAL(10,2) NOT NULL,
    "depositAmount" DECIMAL(10,2) NOT NULL,
    "holdExpiresAt" TIMESTAMPTZ(3),
    "qrToken" TEXT,
    "pxRef" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "Booking_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SeatReservation" (
    "id" TEXT NOT NULL,
    "seatId" TEXT NOT NULL,
    "bookingId" TEXT,
    "tournamentId" TEXT,
    "startAt" TIMESTAMPTZ(3) NOT NULL,
    "endAt" TIMESTAMPTZ(3) NOT NULL,
    "active" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "SeatReservation_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "Booking_qrToken_key" ON "Booking"("qrToken");

-- CreateIndex
CREATE UNIQUE INDEX "Booking_pxRef_key" ON "Booking"("pxRef");

-- CreateIndex
CREATE INDEX "Booking_gamerId_createdAt_idx" ON "Booking"("gamerId", "createdAt");

-- CreateIndex
CREATE INDEX "Booking_status_startAt_idx" ON "Booking"("status", "startAt");

-- CreateIndex
CREATE INDEX "SeatReservation_seatId_active_idx" ON "SeatReservation"("seatId", "active");

-- CreateIndex
CREATE INDEX "SeatReservation_bookingId_idx" ON "SeatReservation"("bookingId");

-- AddForeignKey
ALTER TABLE "Booking" ADD CONSTRAINT "Booking_gamerId_fkey" FOREIGN KEY ("gamerId") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SeatReservation" ADD CONSTRAINT "SeatReservation_seatId_fkey" FOREIGN KEY ("seatId") REFERENCES "Seat"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SeatReservation" ADD CONSTRAINT "SeatReservation_bookingId_fkey" FOREIGN KEY ("bookingId") REFERENCES "Booking"("id") ON DELETE SET NULL ON UPDATE CASCADE;


-- Enable PostgreSQL GiST support
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- Ensure valid booking intervals
ALTER TABLE "Booking"
ADD CONSTRAINT "Booking_valid_time"
CHECK ("endAt" > "startAt");

-- Ensure valid reservation intervals
ALTER TABLE "SeatReservation"
ADD CONSTRAINT "SeatReservation_valid_time"
CHECK ("endAt" > "startAt");

-- Each reservation belongs to a booking
-- or a tournament, but not both
ALTER TABLE "SeatReservation"
ADD CONSTRAINT "SeatReservation_one_source"
CHECK (
  ("bookingId" IS NOT NULL)
  <>
  ("tournamentId" IS NOT NULL)
);

-- Prevent active reservations from overlapping
-- for the same gaming seat
ALTER TABLE "SeatReservation"
ADD CONSTRAINT "SeatReservation_no_overlap"
EXCLUDE USING gist (
  "seatId" WITH =,
  tstzrange("startAt", "endAt", '[)') WITH &&
)
WHERE ("active" = true);

