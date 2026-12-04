/*
  Warnings:

  - A unique constraint covering the columns `[khaltiPidx]` on the table `Payment` will be added. If there are existing duplicate values, this will fail.

*/
-- AlterTable
ALTER TABLE "Payment" ADD COLUMN     "khaltiExpiresAt" TIMESTAMPTZ(3),
ADD COLUMN     "khaltiPaymentUrl" TEXT,
ADD COLUMN     "khaltiPidx" TEXT;

-- CreateIndex
CREATE UNIQUE INDEX "Payment_khaltiPidx_key" ON "Payment"("khaltiPidx");
