import { Request, Response } from "express";
import { z } from "zod";
import { Role } from "@prisma/client";
import { prisma } from "../config/prisma";

function resolveBakeryId(req: Request): string | null {
  if (req.user!.role === Role.ADMIN) return (req.query.bakeryId as string) ?? null;
  return req.user!.bakeryId;
}

export async function listCategories(req: Request, res: Response) {
  const bakeryId = resolveBakeryId(req);
  if (!bakeryId) {
    res.status(400).json({ error: "bakeryId is required" });
    return;
  }
  const categories = await prisma.category.findMany({
    where: { bakeryId },
    include: { _count: { select: { products: true } } },
    orderBy: { name: "asc" },
  });
  res.json(
    categories.map((c) => ({
      id: c.id,
      name: c.name,
      color: c.color,
      icon: c.icon,
      createdAt: c.createdAt,
      productCount: c._count.products,
    })),
  );
}

const createCategorySchema = z.object({
  name: z.string().min(1),
  color: z.string().optional(),
  icon: z.string().optional(),
});

export async function createCategory(req: Request, res: Response) {
  const parsed = createCategorySchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const bakeryId = resolveBakeryId(req);
  if (!bakeryId) {
    res.status(400).json({ error: "bakeryId is required" });
    return;
  }
  const existing = await prisma.category.findFirst({ where: { bakeryId, name: parsed.data.name } });
  if (existing) {
    res.status(409).json({ error: "A category with this name already exists" });
    return;
  }
  const category = await prisma.category.create({ data: { ...parsed.data, bakeryId } });
  res.status(201).json(category);
}

const updateCategorySchema = createCategorySchema.partial();

export async function updateCategory(req: Request, res: Response) {
  const parsed = updateCategorySchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const bakeryId = resolveBakeryId(req);
  const category = await prisma.category.findFirst({
    where: { id: req.params.id, bakeryId: bakeryId ?? undefined },
  });
  if (!category) {
    res.status(404).json({ error: "Category not found" });
    return;
  }
  const updated = await prisma.category.update({ where: { id: category.id }, data: parsed.data });
  res.json(updated);
}

export async function deleteCategory(req: Request, res: Response) {
  const bakeryId = resolveBakeryId(req);
  const category = await prisma.category.findFirst({
    where: { id: req.params.id, bakeryId: bakeryId ?? undefined },
  });
  if (!category) {
    res.status(404).json({ error: "Category not found" });
    return;
  }
  await prisma.product.updateMany({ where: { categoryId: category.id }, data: { categoryId: null } });
  await prisma.category.delete({ where: { id: category.id } });
  res.status(204).send();
}
