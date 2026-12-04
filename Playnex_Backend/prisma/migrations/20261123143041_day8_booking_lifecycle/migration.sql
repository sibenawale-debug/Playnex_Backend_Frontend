-- CreateEnum
CREATE TYPE "RefundStatus" AS ENUM ('NONE', 'MOCK_REFUNDED', 'FORFEITED');

-- AlterTable
ALTER TABLE "Booking" ADD COLUMN     "cancelledAt" TIMESTAMPTZ(3),
ADD COLUMN     "mockDepositConfirmedAt" TIMESTAMPTZ(3),
ADD COLUMN     "refundAmount" DECIMAL(10,2) NOT NULL DEFAULT 0,
ADD COLUMN     "refundStatus" "RefundStatus" NOT NULL DEFAULT 'NONE';

-- AlterTable
ALTER TABLE "Settings" ADD COLUMN     "refundCutoffMinutes" INTEGER NOT NULL DEFAULT 120;
