-- AlterTable
ALTER TABLE "Booking" ADD COLUMN     "checkedInAt" TIMESTAMPTZ(3),
ADD COLUMN     "noShowMarkedAt" TIMESTAMPTZ(3);
