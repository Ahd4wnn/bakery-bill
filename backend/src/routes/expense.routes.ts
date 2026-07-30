import { Router } from "express";
import { Role } from "@prisma/client";
import { requireAuth, requireRole, blockIfSubscriptionLocked } from "../middleware/auth.middleware";
import { asyncHandler } from "../utils/asyncHandler";
import { listExpenses, createExpense, deleteExpense } from "../controllers/expense.controller";

export const expenseRouter = Router();

// Salespeople track their own expenses too now, alongside Owner/Admin.
expenseRouter.use(requireAuth, requireRole(Role.ADMIN, Role.OWNER, Role.SALESPERSON));

expenseRouter.get("/", asyncHandler(listExpenses));
expenseRouter.post("/", blockIfSubscriptionLocked, asyncHandler(createExpense));
expenseRouter.delete("/:id", blockIfSubscriptionLocked, asyncHandler(deleteExpense));
