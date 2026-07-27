import { Router } from "express";
import { Role } from "@prisma/client";
import { requireAuth, requireRole, blockIfSubscriptionLocked } from "../middleware/auth.middleware";
import { asyncHandler } from "../utils/asyncHandler";
import { listCategories, createCategory, updateCategory, deleteCategory } from "../controllers/category.controller";

export const categoryRouter = Router();

categoryRouter.use(
  requireAuth,
  requireRole(Role.ADMIN, Role.OWNER, Role.PRODUCTION_STAFF, Role.SALESPERSON),
);

const categoryManagersOnly = requireRole(Role.ADMIN, Role.OWNER, Role.PRODUCTION_STAFF);

categoryRouter.get("/", asyncHandler(listCategories));
categoryRouter.post("/", categoryManagersOnly, blockIfSubscriptionLocked, asyncHandler(createCategory));
categoryRouter.patch("/:id", categoryManagersOnly, blockIfSubscriptionLocked, asyncHandler(updateCategory));
categoryRouter.delete("/:id", categoryManagersOnly, blockIfSubscriptionLocked, asyncHandler(deleteCategory));
