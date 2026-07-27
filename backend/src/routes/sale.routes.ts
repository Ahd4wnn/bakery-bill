import { Router } from "express";
import { Role } from "@prisma/client";
import { requireAuth, requireRole, blockIfSubscriptionLocked } from "../middleware/auth.middleware";
import { asyncHandler } from "../utils/asyncHandler";
import { createSale, listSales, getSale } from "../controllers/sale.controller";

export const saleRouter = Router();

saleRouter.use(requireAuth, requireRole(Role.ADMIN, Role.OWNER, Role.PRODUCTION_STAFF, Role.SALESPERSON));

saleRouter.get("/", asyncHandler(listSales));
saleRouter.post("/", blockIfSubscriptionLocked, asyncHandler(createSale));
saleRouter.get("/:id", asyncHandler(getSale));
