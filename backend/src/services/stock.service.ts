import { NotificationType } from "@prisma/client";
import { prisma } from "../config/prisma";

/** Raises OUT_OF_STOCK / LOW_STOCK notifications after a stock decrease. */
export async function checkLowStock(productId: string, currentStock: number): Promise<void> {
  const product = await prisma.product.findUnique({ where: { id: productId } });
  if (!product) return;

  if (currentStock <= 0) {
    await prisma.notification.create({
      data: {
        bakeryId: product.bakeryId,
        type: NotificationType.OUT_OF_STOCK,
        productId,
        message: `${product.name} is out of stock.`,
      },
    });
  } else if (currentStock <= product.reorderThreshold) {
    await prisma.notification.create({
      data: {
        bakeryId: product.bakeryId,
        type: NotificationType.LOW_STOCK,
        productId,
        message: `${product.name} is running low (${currentStock} ${product.unit} left).`,
      },
    });
  }
}
