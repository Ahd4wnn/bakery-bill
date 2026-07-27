import { Router } from "express";
import { Role } from "@prisma/client";
import { requireAuth, requireRole } from "../middleware/auth.middleware";
import { asyncHandler } from "../utils/asyncHandler";
import {
  listOwners,
  createOwner,
  updateOwner,
  setOwnerActive,
  setOwnerSubscription,
  sendBroadcastNotification,
  resetOwnerPassword,
  deleteOwner,
  getOverview,
  getOwnerStaff,
  listAllCustomers,
  exportCustomers,
  exportOwners,
} from "../controllers/admin.controller";

export const adminRouter = Router();

adminRouter.use(requireAuth, requireRole(Role.ADMIN));

adminRouter.get("/overview", asyncHandler(getOverview));

adminRouter.get("/owners", asyncHandler(listOwners));
adminRouter.get("/owners/export", asyncHandler(exportOwners));
adminRouter.post("/owners", asyncHandler(createOwner));
adminRouter.patch("/owners/:id", asyncHandler(updateOwner));
adminRouter.patch("/owners/:id/active", asyncHandler(setOwnerActive));
adminRouter.patch("/owners/:id/subscription", asyncHandler(setOwnerSubscription));
adminRouter.patch("/owners/:id/password", asyncHandler(resetOwnerPassword));
adminRouter.delete("/owners/:id", asyncHandler(deleteOwner));
adminRouter.get("/owners/:id/staff", asyncHandler(getOwnerStaff));

adminRouter.post("/notifications/broadcast", asyncHandler(sendBroadcastNotification));

adminRouter.get("/customers", asyncHandler(listAllCustomers));
adminRouter.get("/customers/export", asyncHandler(exportCustomers));
