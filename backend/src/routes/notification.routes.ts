import { Router } from "express";
import { Role } from "@prisma/client";
import { requireAuth, requireRole } from "../middleware/auth.middleware";
import { asyncHandler } from "../utils/asyncHandler";
import { listNotifications, markNotificationRead } from "../controllers/notification.controller";

export const notificationRouter = Router();

notificationRouter.use(requireAuth, requireRole(Role.OWNER, Role.PRODUCTION_STAFF, Role.SALESPERSON));

notificationRouter.get("/", asyncHandler(listNotifications));
notificationRouter.patch("/:id/read", asyncHandler(markNotificationRead));
