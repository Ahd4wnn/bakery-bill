import { Request, Response } from "express";
import { z } from "zod";
import { Role } from "@prisma/client";
import { prisma } from "../config/prisma";

function resolveBakeryId(req: Request): string | null {
  if (req.user!.role === Role.ADMIN) return (req.query.bakeryId as string) ?? null;
  return req.user!.bakeryId;
}

export async function listExpenses(req: Request, res: Response) {
  const bakeryId = resolveBakeryId(req);
  if (!bakeryId) {
    res.status(400).json({ error: "bakeryId is required" });
    return;
  }
  const expenses = await prisma.expense.findMany({
    where: { bakeryId },
    include: { addedBy: { select: { name: true } } },
    orderBy: { date: "desc" },
  });
  res.json(expenses);
}

const createExpenseSchema = z.object({
  category: z.string().min(1),
  amount: z.coerce.number().positive(),
  description: z.string().optional(),
  date: z.coerce.date().optional(),
});

export async function createExpense(req: Request, res: Response) {
  const parsed = createExpenseSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const bakeryId = req.user!.bakeryId;
  if (!bakeryId) {
    res.status(400).json({ error: "No bakery associated with this account" });
    return;
  }
  const expense = await prisma.expense.create({
    data: { ...parsed.data, bakeryId, addedById: req.user!.sub },
  });
  res.status(201).json(expense);
}

export async function deleteExpense(req: Request, res: Response) {
  const bakeryId = resolveBakeryId(req);
  const expense = await prisma.expense.findFirst({ where: { id: req.params.id, bakeryId: bakeryId ?? undefined } });
  if (!expense) {
    res.status(404).json({ error: "Expense not found" });
    return;
  }
  await prisma.expense.delete({ where: { id: expense.id } });
  res.status(204).send();
}
