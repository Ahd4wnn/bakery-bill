import { Request, Response } from "express";
import { z } from "zod";
import { PaymentMethod, Role } from "@prisma/client";
import { prisma } from "../config/prisma";
import { createSaleInTransaction, updateSaleHeader, deleteSaleAndRestoreStock, SaleError, SALE_INCLUDE } from "../services/sale.service";

function resolveBakeryId(req: Request): string | null {
  if (req.user!.role === Role.ADMIN) return (req.query.bakeryId as string) ?? null;
  return req.user!.bakeryId;
}

const createSaleSchema = z.object({
  customerId: z.string().optional(),
  items: z.array(z.object({ productId: z.string(), quantity: z.coerce.number().int().positive() })).min(1),
  discount: z.coerce.number().nonnegative().optional(),
  tax: z.coerce.number().nonnegative().optional(),
  paymentMethod: z.nativeEnum(PaymentMethod),
  amountPaid: z.coerce.number().nonnegative(),
  clientRequestId: z.string().optional(),
});

export async function createSale(req: Request, res: Response) {
  const parsed = createSaleSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const bakeryId = req.user!.bakeryId;
  if (!bakeryId) {
    res.status(400).json({ error: "No bakery associated with this account" });
    return;
  }

  try {
    const sale = await createSaleInTransaction({ ...parsed.data, bakeryId, salespersonId: req.user!.sub });
    res.status(201).json(sale);
  } catch (err) {
    if (err instanceof SaleError) {
      res.status(err.status).json({ error: err.message });
      return;
    }
    throw err;
  }
}

export async function listSales(req: Request, res: Response) {
  const bakeryId = resolveBakeryId(req);
  if (!bakeryId) {
    res.status(400).json({ error: "bakeryId is required" });
    return;
  }
  const sales = await prisma.sale.findMany({
    where: { bakeryId },
    include: SALE_INCLUDE,
    orderBy: { createdAt: "desc" },
  });
  res.json(sales);
}

export async function getSale(req: Request, res: Response) {
  const bakeryId = resolveBakeryId(req);
  const sale = await prisma.sale.findFirst({
    where: { id: req.params.id, bakeryId: bakeryId ?? undefined },
    include: SALE_INCLUDE,
  });
  if (!sale) {
    res.status(404).json({ error: "Sale not found" });
    return;
  }
  res.json(sale);
}

const updateSaleSchema = z.object({
  discount: z.coerce.number().nonnegative().optional(),
  tax: z.coerce.number().nonnegative().optional(),
  paymentMethod: z.nativeEnum(PaymentMethod).optional(),
  amountPaid: z.coerce.number().nonnegative().optional(),
});

/** Owner-only, header fields only (see `updateSaleHeader`'s doc comment) --
 * gated by requireRole in the router. */
export async function updateSale(req: Request, res: Response) {
  const parsed = updateSaleSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const bakeryId = req.user!.bakeryId;
  if (!bakeryId) {
    res.status(400).json({ error: "No bakery associated with this account" });
    return;
  }
  try {
    const sale = await updateSaleHeader(req.params.id, bakeryId, parsed.data);
    res.json(sale);
  } catch (err) {
    if (err instanceof SaleError) {
      res.status(err.status).json({ error: err.message });
      return;
    }
    throw err;
  }
}

/** Owner-only -- gated by requireRole in the router. Restores the stock the
 * sale consumed (see `deleteSaleAndRestoreStock`'s doc comment). */
export async function deleteSale(req: Request, res: Response) {
  const bakeryId = req.user!.bakeryId;
  if (!bakeryId) {
    res.status(400).json({ error: "No bakery associated with this account" });
    return;
  }
  try {
    await deleteSaleAndRestoreStock(req.params.id, bakeryId);
    res.status(204).send();
  } catch (err) {
    if (err instanceof SaleError) {
      res.status(err.status).json({ error: err.message });
      return;
    }
    throw err;
  }
}
