-- These five columns existed in schema.prisma but had no migration, so
-- `prisma migrate deploy` left them out of the deployed database. Registration
-- then failed with a 500 after the User row was already committed: the
-- follow-up `bakery.create` writes `trialEndsAt`/`enforceSubscription`, which
-- did not exist as columns. Every column is NOT NULL with a default, so
-- existing Bakery rows backfill without a table rewrite of user-visible data.
--
-- `trialEndsAt` defaults to now(), meaning any bakery that predates this
-- migration lands with an already-expired trial. That is intentional and
-- harmless: `enforceSubscription` defaults to false, so nothing is locked out
-- until an Admin opts that bakery in.

-- AlterTable
ALTER TABLE "Bakery" ADD COLUMN     "gstEnabled" BOOLEAN NOT NULL DEFAULT true,
ADD COLUMN     "gstRate" DECIMAL(5,2) NOT NULL DEFAULT 5,
ADD COLUMN     "trialEndsAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
ADD COLUMN     "isSubscribed" BOOLEAN NOT NULL DEFAULT false,
ADD COLUMN     "enforceSubscription" BOOLEAN NOT NULL DEFAULT false;
