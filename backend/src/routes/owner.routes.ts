import { Router } from "express";
import { Role } from "@prisma/client";
import { requireAuth, requireBakery, requireRole } from "../middleware/auth.middleware";
import { asyncHandler } from "../utils/asyncHandler";
import {
  createStaff,
  listStaff,
  updateStaff,
  setStaffActive,
  resetStaffPassword,
  deleteStaff,
} from "../controllers/staff.controller";
import { getOwnerAnalytics } from "../controllers/analytics.controller";

export const ownerRouter = Router();

ownerRouter.use(requireAuth, requireRole(Role.OWNER), requireBakery);

ownerRouter.get("/analytics", asyncHandler(getOwnerAnalytics));
ownerRouter.get("/staff", asyncHandler(listStaff));
ownerRouter.post("/staff", asyncHandler(createStaff));
ownerRouter.patch("/staff/:id", asyncHandler(updateStaff));
ownerRouter.patch("/staff/:id/active", asyncHandler(setStaffActive));
ownerRouter.patch("/staff/:id/password", asyncHandler(resetStaffPassword));
ownerRouter.delete("/staff/:id", asyncHandler(deleteStaff));
