import { Router } from "express";
import { Role } from "@prisma/client";
import { requireAuth, requireRole } from "../middleware/auth.middleware";
import { asyncHandler } from "../utils/asyncHandler";
import { getMyBakery, updateMyBakery } from "../controllers/bakery.controller";

export const bakeryRouter = Router();

bakeryRouter.use(requireAuth, requireRole(Role.OWNER, Role.PRODUCTION_STAFF, Role.SALESPERSON));

bakeryRouter.get("/me", asyncHandler(getMyBakery));
bakeryRouter.patch("/me", requireRole(Role.OWNER), asyncHandler(updateMyBakery));
