import { Request, Response } from "express";
import { prisma } from "../config/prisma";

const TREND_DAYS = 14;
const TOP_PRODUCTS_LIMIT = 5;

export async function getOwnerAnalytics(req: Request, res: Response) {
  const bakeryId = req.user!.bakeryId!;
  const startOfToday = new Date();
  startOfToday.setHours(0, 0, 0, 0);
  const sevenDaysAgo = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000);

  const [
    totalProducts,
    totalCategories,
    stockAgg,
    outOfStock,
    products,
    salesToday,
    sales7Days,
    cashTotal,
    upiTotal,
    trendRows,
    topProductRows,
  ] = await Promise.all([
    prisma.product.count({ where: { bakeryId, isActive: true } }),
    prisma.category.count({ where: { bakeryId } }),
    prisma.product.aggregate({ where: { bakeryId, isActive: true }, _sum: { currentStock: true } }),
    prisma.product.count({ where: { bakeryId, isActive: true, currentStock: 0 } }),
    prisma.product.findMany({ where: { bakeryId, isActive: true }, select: { currentStock: true, reorderThreshold: true } }),
    prisma.sale.aggregate({ where: { bakeryId, createdAt: { gte: startOfToday } }, _count: true, _sum: { totalAmount: true } }),
    prisma.sale.aggregate({ where: { bakeryId, createdAt: { gte: sevenDaysAgo } }, _count: true, _sum: { totalAmount: true } }),
    prisma.sale.aggregate({ where: { bakeryId, paymentMethod: "CASH" }, _sum: { amountPaid: true } }),
    prisma.sale.aggregate({ where: { bakeryId, paymentMethod: { in: ["UPI", "UPI_CASH"] } }, _sum: { amountPaid: true } }),
    // TREND_DAYS is a fixed internal constant, not user input -- safe to
    // inline directly (Prisma's tagged-template interpolation can't be used
    // inside an INTERVAL literal, since it always binds as a query parameter).
    // bakeryId is interpolated normally, which Prisma binds safely.
    prisma.$queryRaw<{ day: Date; count: bigint; revenue: string | null }[]>`
      SELECT date_trunc('day', "createdAt") AS day, COUNT(*) AS count, SUM("totalAmount") AS revenue
      FROM "Sale"
      WHERE "bakeryId" = ${bakeryId} AND "createdAt" >= NOW() - INTERVAL '14 days'
      GROUP BY day
      ORDER BY day ASC
    `,
    prisma.$queryRaw<{ name: string; revenue: string | null; quantity: bigint | null }[]>`
      SELECT p.name AS name, SUM(si.subtotal) AS revenue, SUM(si.quantity) AS quantity
      FROM "SaleItem" si
      JOIN "Sale" s ON s.id = si."saleId"
      JOIN "Product" p ON p.id = si."productId"
      WHERE s."bakeryId" = ${bakeryId} AND s."createdAt" >= NOW() - INTERVAL '30 days'
      GROUP BY p.id, p.name
      ORDER BY revenue DESC
      LIMIT ${TOP_PRODUCTS_LIMIT}
    `,
  ]);

  const runningLow = products.filter((p) => p.currentStock > 0 && p.currentStock <= p.reorderThreshold).length;

  // Fill every day in the window (including zero-sale days) so the chart
  // renders a continuous axis instead of only the days with activity.
  const byDay = new Map(trendRows.map((r) => [r.day.toISOString().slice(0, 10), r]));
  const salesTrend = [];
  for (let i = TREND_DAYS - 1; i >= 0; i--) {
    const date = new Date();
    date.setUTCDate(date.getUTCDate() - i);
    const key = date.toISOString().slice(0, 10);
    const row = byDay.get(key);
    salesTrend.push({
      date: key,
      count: row ? Number(row.count) : 0,
      revenue: row?.revenue ? Number(row.revenue) : 0,
    });
  }

  const topProducts = topProductRows.map((r) => ({
    name: r.name,
    revenue: r.revenue ? Number(r.revenue) : 0,
    quantity: r.quantity ? Number(r.quantity) : 0,
  }));

  res.json({
    totalProducts,
    totalCategories,
    unitsInStock: stockAgg._sum.currentStock ?? 0,
    outOfStock,
    runningLow,
    salesTodayAmount: salesToday._sum.totalAmount ?? 0,
    salesTodayCount: salesToday._count,
    sales7DaysAmount: sales7Days._sum.totalAmount ?? 0,
    sales7DaysCount: sales7Days._count,
    cashCollected: cashTotal._sum.amountPaid ?? 0,
    upiCollected: upiTotal._sum.amountPaid ?? 0,
    salesTrend,
    topProducts,
  });
}
