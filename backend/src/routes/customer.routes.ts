import { Router } from "express";
import { Role } from "@prisma/client";
import { requireAuth, requireRole, blockIfSubscriptionLocked } from "../middleware/auth.middleware";
import { asyncHandler } from "../utils/asyncHandler";
import { listCustomers, getCustomer, createCustomer, updateCustomer, deleteCustomer } from "../controllers/customer.controller";

export const customerRouter = Router();

customerRouter.use(
  requireAuth,
  requireRole(Role.ADMIN, Role.OWNER, Role.SALESPERSON, Role.PRODUCTION_STAFF),
);

customerRouter.get("/", asyncHandler(listCustomers));
customerRouter.post("/", blockIfSubscriptionLocked, asyncHandler(createCustomer));
customerRouter.get("/:id", asyncHandler(getCustomer));
customerRouter.patch("/:id", blockIfSubscriptionLocked, asyncHandler(updateCustomer));
// Deleting a customer record outright (not just deactivating) is an
// Owner/Admin-only responsibility.
customerRouter.delete("/:id", requireRole(Role.ADMIN, Role.OWNER), blockIfSubscriptionLocked, asyncHandler(deleteCustomer));
