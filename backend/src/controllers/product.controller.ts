import { Request, Response } from "express";
import { z } from "zod";
import { Role } from "@prisma/client";
import { prisma } from "../config/prisma";
import { checkLowStock } from "../services/stock.service";

function resolveBakeryId(req: Request): string | null {
  if (req.user!.role === Role.ADMIN) return (req.query.bakeryId as string) ?? null;
  return req.user!.bakeryId;
}

function imageUrlFor(req: Request, filename?: string): string | undefined {
  if (!filename) return undefined;
  return `/uploads/products/${filename}`;
}

function serializeProduct(p: {
  id: string;
  name: string;
  description: string | null;
  unitPrice: unknown;
  unit: string;
  imageUrl: string | null;
  barcode: string | null;
  reorderThreshold: number;
  currentStock: number;
  isActive: boolean;
  category: { id: string; name: string } | null;
}) {
  return {
    id: p.id,
    name: p.name,
    description: p.description,
    unitPrice: p.unitPrice,
    unit: p.unit,
    imageUrl: p.imageUrl,
    barcode: p.barcode,
    reorderThreshold: p.reorderThreshold,
    currentStock: p.currentStock,
    isLowStock: p.currentStock <= p.reorderThreshold,
    isActive: p.isActive,
    category: p.category ? { id: p.category.id, name: p.category.name } : null,
  };
}

export async function getProduct(req: Request, res: Response) {
  const bakeryId = resolveBakeryId(req);
  const product = await prisma.product.findFirst({
    where: { id: req.params.id, bakeryId: bakeryId ?? undefined },
    include: { category: true },
  });
  if (!product) {
    res.status(404).json({ error: "Product not found" });
    return;
  }
  res.json(serializeProduct(product));
}

export async function listProducts(req: Request, res: Response) {
  const bakeryId = resolveBakeryId(req);
  if (!bakeryId) {
    res.status(400).json({ error: "bakeryId is required" });
    return;
  }

  const { search, categoryId, lowStockOnly, includeInactive } = req.query as {
    search?: string;
    categoryId?: string;
    lowStockOnly?: string;
    includeInactive?: string;
  };

  // Matches per word rather than the whole phrase as a single substring, so
  // spoken queries like "show me the chocolate croissant" (filler words,
  // words out of order) still find "Chocolate Croissant". Any word matching
  // is enough (OR, not AND) since voice queries commonly include filler
  // words ("show", "find") that would never appear in a product name.
  const stopWords = new Set(["show", "me", "the", "a", "an", "find", "search", "for", "of"]);
  const searchWords = search
    ? search
        .replace(/[.,!?]/g, " ")
        .split(/\s+/)
        .map((w) => w.trim().toLowerCase())
        .filter((w) => w && !stopWords.has(w))
    : [];

  const products = await prisma.product.findMany({
    where: {
      bakeryId,
      ...(includeInactive === "true" ? {} : { isActive: true }),
      ...(categoryId ? { categoryId } : {}),
      ...(searchWords.length
        ? { OR: searchWords.map((word) => ({ name: { contains: word, mode: "insensitive" as const } })) }
        : {}),
    },
    include: { category: true },
    orderBy: { name: "asc" },
  });

  const filtered = lowStockOnly === "true" ? products.filter((p) => p.currentStock <= p.reorderThreshold) : products;

  res.json(filtered.map(serializeProduct));
}

const createProductSchema = z.object({
  name: z.string().min(1),
  categoryId: z.string().optional(),
  description: z.string().optional(),
  unitPrice: z.coerce.number().nonnegative(),
  unit: z.string().default("pcs"),
  barcode: z.string().optional(),
  reorderThreshold: z.coerce.number().int().nonnegative().default(5),
});

export async function createProduct(req: Request, res: Response) {
  const parsed = createProductSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const bakeryId = resolveBakeryId(req);
  if (!bakeryId) {
    res.status(400).json({ error: "bakeryId is required" });
    return;
  }

  const product = await prisma.product.create({
    data: {
      ...parsed.data,
      bakeryId,
      imageUrl: imageUrlFor(req, req.file?.filename),
    },
    include: { category: true },
  });
  res.status(201).json(serializeProduct(product));
}

const bulkRowSchema = z.object({
  name: z.string().min(1),
  categoryName: z.string().optional(),
  unitPrice: z.coerce.number().nonnegative(),
  unit: z.string().optional(),
  initialStock: z.coerce.number().int().nonnegative().optional(),
});
const bulkCreateSchema = z.object({ rows: z.array(bulkRowSchema).min(1).max(1000) });

/**
 * Bulk product import from a CSV/Excel file the client has already parsed
 * into plain rows -- keeps file-format parsing entirely client-side so this
 * endpoint only deals with validated JSON, same as every other write route.
 * Category names are matched case-insensitively and auto-created if new.
 * A row with initialStock > 0 gets a real StockBatch (not just a bare
 * currentStock bump) so FEFO sale consumption has something to draw from;
 * since a simple spreadsheet has no per-item mfg/exp dates, batches default
 * to today / +90 days -- editable afterward like any other batch.
 */
export async function bulkCreateProducts(req: Request, res: Response) {
  const parsed = bulkCreateSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const bakeryId = resolveBakeryId(req);
  if (!bakeryId) {
    res.status(400).json({ error: "bakeryId is required" });
    return;
  }

  const results: Array<{ row: number; name: string; status: "created" | "error"; error?: string }> = [];
  const mfgDate = new Date();
  const expDate = new Date(Date.now() + 90 * 24 * 60 * 60 * 1000);

  for (let i = 0; i < parsed.data.rows.length; i++) {
    const row = parsed.data.rows[i];
    try {
      let categoryId: string | undefined;
      if (row.categoryName?.trim()) {
        const trimmedName = row.categoryName.trim();
        const existing = await prisma.category.findFirst({
          where: { bakeryId, name: { equals: trimmedName, mode: "insensitive" } },
        });
        categoryId = existing?.id ?? (await prisma.category.create({ data: { bakeryId, name: trimmedName } })).id;
      }

      await prisma.$transaction(async (tx) => {
        const product = await tx.product.create({
          data: {
            bakeryId,
            categoryId,
            name: row.name.trim(),
            unitPrice: row.unitPrice,
            unit: row.unit?.trim() || "pcs",
          },
        });
        if (row.initialStock && row.initialStock > 0) {
          await tx.stockBatch.create({
            data: {
              productId: product.id,
              batchNo: "BULK",
              mfgDate,
              expDate,
              quantity: row.initialStock,
              remainingQty: row.initialStock,
              createdById: req.user!.sub,
            },
          });
          await tx.product.update({ where: { id: product.id }, data: { currentStock: row.initialStock } });
        }
      });
      results.push({ row: i + 1, name: row.name, status: "created" });
    } catch (err) {
      results.push({ row: i + 1, name: row.name, status: "error", error: err instanceof Error ? err.message : "Unknown error" });
    }
  }

  const created = results.filter((r) => r.status === "created").length;
  res.status(201).json({ created, failed: results.length - created, results });
}

const updateProductSchema = z.object({
  name: z.string().min(1).optional(),
  categoryId: z.string().nullable().optional(),
  description: z.string().optional(),
  unitPrice: z.coerce.number().nonnegative().optional(),
  unit: z.string().optional(),
  barcode: z.string().optional(),
  reorderThreshold: z.coerce.number().int().nonnegative().optional(),
});

export async function updateProduct(req: Request, res: Response) {
  const parsed = updateProductSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const bakeryId = resolveBakeryId(req);
  const product = await prisma.product.findFirst({ where: { id: req.params.id, bakeryId: bakeryId ?? undefined } });
  if (!product) {
    res.status(404).json({ error: "Product not found" });
    return;
  }

  const imageUrl = imageUrlFor(req, req.file?.filename);

  const updated = await prisma.product.update({
    where: { id: product.id },
    data: { ...parsed.data, ...(imageUrl ? { imageUrl } : {}) },
    include: { category: true },
  });
  res.json(serializeProduct(updated));
}

export async function setProductActive(req: Request, res: Response) {
  const { isActive } = z.object({ isActive: z.boolean() }).parse(req.body);
  const bakeryId = resolveBakeryId(req);
  const product = await prisma.product.findFirst({ where: { id: req.params.id, bakeryId: bakeryId ?? undefined } });
  if (!product) {
    res.status(404).json({ error: "Product not found" });
    return;
  }
  await prisma.product.update({ where: { id: product.id }, data: { isActive } });
  res.json({ id: product.id, isActive });
}

const adjustStockSchema = z.object({
  delta: z.coerce.number().int().refine((n) => n !== 0, "delta must be non-zero"),
  reason: z.string().min(1),
});

/** Manual stock correction for wastage, spoilage, or count fixes — not tied to a specific batch. */
export async function adjustStock(req: Request, res: Response) {
  const parsed = adjustStockSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const bakeryId = resolveBakeryId(req);
  const product = await prisma.product.findFirst({ where: { id: req.params.id, bakeryId: bakeryId ?? undefined } });
  if (!product) {
    res.status(404).json({ error: "Product not found" });
    return;
  }

  const { delta } = parsed.data;
  if (delta < 0 && product.currentStock + delta < 0) {
    res.status(400).json({ error: `Only ${product.currentStock} ${product.unit} in stock` });
    return;
  }

  const updated = await prisma.product.update({
    where: { id: product.id },
    data: { currentStock: { increment: delta } },
  });

  if (delta < 0) {
    await checkLowStock(product.id, updated.currentStock);
  }

  res.json({ id: updated.id, currentStock: updated.currentStock });
}

export async function deleteProduct(req: Request, res: Response) {
  const bakeryId = resolveBakeryId(req);
  const product = await prisma.product.findFirst({ where: { id: req.params.id, bakeryId: bakeryId ?? undefined } });
  if (!product) {
    res.status(404).json({ error: "Product not found" });
    return;
  }
  // Only actual sales are a real reason to block deletion (it would corrupt
  // invoice history). Unsold stock batches and their notifications are safe
  // to clear out — every product created through the normal "Add Product"
  // flow gets an initial batch, so blocking on batches alone meant almost
  // no product could ever be hard-deleted.
  const saleItemCount = await prisma.saleItem.count({ where: { productId: product.id } });
  if (saleItemCount > 0) {
    res.status(409).json({ error: "This product has sales history and can't be deleted. Deactivate it instead." });
    return;
  }
  await prisma.$transaction([
    prisma.notification.deleteMany({ where: { productId: product.id } }),
    prisma.stockBatch.deleteMany({ where: { productId: product.id } }),
    prisma.product.delete({ where: { id: product.id } }),
  ]);
  res.status(204).send();
}
