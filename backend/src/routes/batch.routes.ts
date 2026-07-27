import { Router } from "express";
import { Role } from "@prisma/client";
import { requireAuth, requireRole, blockIfSubscriptionLocked } from "../middleware/auth.middleware";
import { asyncHandler } from "../utils/asyncHandler";
import { listBatches, createBatch, deleteBatch } from "../controllers/batch.controller";

export const batchRouter = Router();

batchRouter.use(requireAuth, requireRole(Role.ADMIN, Role.OWNER, Role.PRODUCTION_STAFF, Role.SALESPERSON));

batchRouter.get("/", asyncHandler(listBatches));
// Salesperson can add an initial batch when quick-adding a product mid-sale,
// but not remove batches -- that stays a managers-only responsibility.
batchRouter.post(
  "/",
  requireRole(Role.ADMIN, Role.OWNER, Role.PRODUCTION_STAFF, Role.SALESPERSON),
  blockIfSubscriptionLocked,
  asyncHandler(createBatch),
);
batchRouter.delete(
  "/:id",
  requireRole(Role.ADMIN, Role.OWNER, Role.PRODUCTION_STAFF),
  blockIfSubscriptionLocked,
  asyncHandler(deleteBatch),
);
