import { Request, Response } from "express";
import { z } from "zod";
import { Role } from "@prisma/client";
import { prisma } from "../config/prisma";
import { checkLowStock } from "../services/stock.service";

async function findOwnProduct(req: Request, productId: string) {
  const bakeryId = req.user!.role === Role.ADMIN ? (req.query.bakeryId as string) : req.user!.bakeryId;
  return prisma.product.findFirst({ where: { id: productId, bakeryId: bakeryId ?? undefined } });
}

export async function listBatches(req: Request, res: Response) {
  const productId = req.query.productId as string | undefined;
  if (!productId) {
    res.status(400).json({ error: "productId is required" });
    return;
  }
  const product = await findOwnProduct(req, productId);
  if (!product) {
    res.status(404).json({ error: "Product not found" });
    return;
  }
  const batches = await prisma.stockBatch.findMany({ where: { productId }, orderBy: { expDate: "asc" } });
  res.json(batches);
}

const createBatchSchema = z.object({
  productId: z.string().min(1),
  batchNo: z.string().min(1),
  mfgDate: z.coerce.date(),
  expDate: z.coerce.date(),
  quantity: z.coerce.number().int().positive(),
});

export async function createBatch(req: Request, res: Response) {
  const parsed = createBatchSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const { productId, batchNo, mfgDate, expDate, quantity } = parsed.data;

  const product = await findOwnProduct(req, productId);
  if (!product) {
    res.status(404).json({ error: "Product not found" });
    return;
  }

  const [batch] = await prisma.$transaction([
    prisma.stockBatch.create({
      data: { productId, batchNo, mfgDate, expDate, quantity, remainingQty: quantity, createdById: req.user!.sub },
    }),
    prisma.product.update({ where: { id: productId }, data: { currentStock: { increment: quantity } } }),
  ]);

  res.status(201).json(batch);
}

export async function deleteBatch(req: Request, res: Response) {
  const batch = await prisma.stockBatch.findUnique({ where: { id: req.params.id } });
  if (!batch) {
    res.status(404).json({ error: "Batch not found" });
    return;
  }
  const product = await findOwnProduct(req, batch.productId);
  if (!product) {
    res.status(404).json({ error: "Batch not found" });
    return;
  }
  if (batch.remainingQty !== batch.quantity) {
    res.status(409).json({ error: "This batch has already had stock sold from it and can't be removed." });
    return;
  }
  if (product.currentStock < batch.quantity) {
    res.status(409).json({
      error: "Product stock has since been manually adjusted below this batch's quantity — fix the stock count before removing this batch.",
    });
    return;
  }

  const [, updatedProduct] = await prisma.$transaction([
    prisma.stockBatch.delete({ where: { id: batch.id } }),
    prisma.product.update({ where: { id: batch.productId }, data: { currentStock: { decrement: batch.quantity } } }),
  ]);

  await checkLowStock(batch.productId, updatedProduct.currentStock);
  res.status(204).send();
}
