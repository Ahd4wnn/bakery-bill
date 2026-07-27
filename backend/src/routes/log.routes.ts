import { Router } from "express";
import { Role } from "@prisma/client";
import { requireAuth, requireRole, optionalAuth } from "../middleware/auth.middleware";
import { asyncHandler } from "../utils/asyncHandler";
import { listLogs, clearLogs, reportClientError } from "../controllers/log.controller";

export const logRouter = Router();

logRouter.post("/client-error", optionalAuth, asyncHandler(reportClientError));

logRouter.get("/", requireAuth, requireRole(Role.ADMIN), asyncHandler(listLogs));
logRouter.delete("/", requireAuth, requireRole(Role.ADMIN), asyncHandler(clearLogs));
