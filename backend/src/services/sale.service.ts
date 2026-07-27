import { Prisma, PaymentMethod } from "@prisma/client";
import { prisma } from "../config/prisma";
import { checkLowStock } from "./stock.service";

export interface SaleItemInput {
  productId: string;
  quantity: number;
}

export interface CreateSaleInput {
  bakeryId: string;
  salespersonId: string;
  customerId?: string;
  items: SaleItemInput[];
  discount?: number;
  tax?: number;
  paymentMethod: PaymentMethod;
  amountPaid: number;
  clientRequestId?: string;
}

const SALE_INCLUDE = {
  items: { include: { product: { select: { id: true, name: true, unit: true } } } },
  customer: true,
  salesperson: { select: { id: true, name: true } },
  bakery: { select: { id: true, name: true, address: true, phone: true } },
} satisfies Prisma.SaleInclude;

/** Consumes stock oldest-expiry-first; returns the batch the sale item is primarily attributed to. */
async function consumeFefo(
  tx: Prisma.TransactionClient,
  productId: string,
  quantity: number,
): Promise<string | null> {
  const batches = await tx.stockBatch.findMany({
    where: { productId, remainingQty: { gt: 0 } },
    orderBy: { expDate: "asc" },
  });

  let remaining = quantity;
  let primaryBatchId: string | null = null;
  for (const batch of batches) {
    if (remaining <= 0) break;
    const consume = Math.min(batch.remainingQty, remaining);
    await tx.stockBatch.update({ where: { id: batch.id }, data: { remainingQty: { decrement: consume } } });
    primaryBatchId ??= batch.id;
    remaining -= consume;
  }
  return primaryBatchId;
}

export class SaleError extends Error {
  constructor(message: string, public status = 400) {
    super(message);
  }
}

export async function createSaleInTransaction(input: CreateSaleInput) {
  const result = await prisma.$transaction(async (tx) => {
    if (input.clientRequestId) {
      const existing = await tx.sale.findUnique({
        where: { clientRequestId: input.clientRequestId },
        include: SALE_INCLUDE,
      });
      if (existing) return existing;
    }

    const customerId = input.customerId ?? null;

    const products = await tx.product.findMany({
      where: { id: { in: input.items.map((i) => i.productId) }, bakeryId: input.bakeryId, isActive: true },
    });
    const productMap = new Map(products.map((p) => [p.id, p]));

    let subtotal = new Prisma.Decimal(0);
    const itemsData: { productId: string; batchId: string | null; quantity: number; unitPrice: Prisma.Decimal; subtotal: Prisma.Decimal }[] = [];

    for (const item of input.items) {
      const product = productMap.get(item.productId);
      if (!product) throw new SaleError(`Product not found: ${item.productId}`, 404);
      if (product.currentStock < item.quantity) {
        throw new SaleError(`Only ${product.currentStock} ${product.unit} of ${product.name} in stock`, 409);
      }

      const lineSubtotal = product.unitPrice.mul(item.quantity);
      subtotal = subtotal.add(lineSubtotal);

      const batchId = await consumeFefo(tx, product.id, item.quantity);
      itemsData.push({
        productId: product.id,
        batchId,
        quantity: item.quantity,
        unitPrice: product.unitPrice,
        subtotal: lineSubtotal,
      });

      await tx.product.update({ where: { id: product.id }, data: { currentStock: { decrement: item.quantity } } });
    }

    const discount = new Prisma.Decimal(input.discount ?? 0);
    const tax = new Prisma.Decimal(input.tax ?? 0);
    const totalAmount = subtotal.sub(discount).add(tax);

    const bakery = await tx.bakery.update({
      where: { id: input.bakeryId },
      data: { invoiceSeq: { increment: 1 } },
    });
    const invoiceNo = `INV-${String(bakery.invoiceSeq).padStart(5, "0")}`;

    const sale = await tx.sale.create({
      data: {
        bakeryId: input.bakeryId,
        salespersonId: input.salespersonId,
        customerId,
        invoiceNo,
        subtotal,
        discount,
        tax,
        totalAmount,
        paymentMethod: input.paymentMethod,
        amountPaid: input.amountPaid,
        clientRequestId: input.clientRequestId,
        items: { create: itemsData },
      },
      include: SALE_INCLUDE,
    });

    return sale;
  });

  // Low-stock notifications are best-effort and don't need to be part of the sale's atomicity.
  for (const item of result.items) {
    const product = await prisma.product.findUnique({ where: { id: item.productId } });
    if (product) await checkLowStock(product.id, product.currentStock);
  }

  return result;
}

export { SALE_INCLUDE };
