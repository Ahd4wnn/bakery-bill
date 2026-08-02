import { Request, Response } from "express";
import bcrypt from "bcrypt";
import { z } from "zod";
import { Prisma, Role } from "@prisma/client";
import { prisma } from "../config/prisma";
import {
  buildExport,
  contentTypeFor,
  type ExportColumn,
  type ExportFormat,
  type ExportMeta,
} from "../utils/exportBuilders";

function serializeOwner(owner: {
  id: string;
  name: string;
  email: string;
  phone: string | null;
  isActive: boolean;
  ownedBakery: {
    id: string;
    name: string;
    address: string | null;
    phone: string | null;
    email: string | null;
    trialEndsAt: Date;
    isSubscribed: boolean;
    enforceSubscription: boolean;
  } | null;
}) {
  const bakery = owner.ownedBakery;
  const subscriptionLocked = !!bakery && bakery.enforceSubscription && !bakery.isSubscribed && bakery.trialEndsAt < new Date();
  return {
    id: owner.id,
    name: owner.name,
    email: owner.email,
    phone: owner.phone,
    isActive: owner.isActive,
    bakery: bakery && {
      id: bakery.id,
      name: bakery.name,
      address: bakery.address,
      phone: bakery.phone,
      email: bakery.email,
    },
    trialEndsAt: bakery?.trialEndsAt ?? null,
    isSubscribed: bakery?.isSubscribed ?? false,
    enforceSubscription: bakery?.enforceSubscription ?? false,
    subscriptionLocked,
  };
}

export async function listOwners(_req: Request, res: Response) {
  const owners = await prisma.user.findMany({
    where: { role: Role.OWNER },
    include: { ownedBakery: true },
    orderBy: { createdAt: "desc" },
  });

  // One extra round-trip per stat, batched across all owners at once (not
  // N+1 per owner), to give each bakery card its staff/sales counts inline
  // without the client needing separate requests.
  const bakeryIds = owners.map((o) => o.ownedBakery?.id).filter((id): id is string => !!id);
  const [staffCounts, salesAggregates] = await Promise.all([
    prisma.user.groupBy({
      by: ["bakeryId", "role"],
      where: { bakeryId: { in: bakeryIds }, role: { in: [Role.SALESPERSON, Role.PRODUCTION_STAFF] } },
      _count: true,
    }),
    prisma.sale.groupBy({
      by: ["bakeryId"],
      where: { bakeryId: { in: bakeryIds } },
      _count: true,
      _sum: { totalAmount: true },
    }),
  ]);

  const staffByBakery = new Map<string, { salespersonCount: number; productionStaffCount: number }>();
  for (const row of staffCounts) {
    const entry = staffByBakery.get(row.bakeryId!) ?? { salespersonCount: 0, productionStaffCount: 0 };
    if (row.role === Role.SALESPERSON) entry.salespersonCount = row._count;
    if (row.role === Role.PRODUCTION_STAFF) entry.productionStaffCount = row._count;
    staffByBakery.set(row.bakeryId!, entry);
  }
  const salesByBakery = new Map(salesAggregates.map((row) => [row.bakeryId, row]));

  res.json(
    owners.map((owner) => {
      const bakeryId = owner.ownedBakery?.id;
      const staff = bakeryId ? staffByBakery.get(bakeryId) : undefined;
      const sales = bakeryId ? salesByBakery.get(bakeryId) : undefined;
      return {
        ...serializeOwner(owner),
        salespersonCount: staff?.salespersonCount ?? 0,
        productionStaffCount: staff?.productionStaffCount ?? 0,
        totalSales: sales?._count ?? 0,
        totalRevenue: sales?._sum.totalAmount ?? 0,
      };
    }),
  );
}

export async function getOwnerStaff(req: Request, res: Response) {
  const owner = await prisma.user.findFirst({
    where: { id: req.params.id, role: Role.OWNER },
    include: { ownedBakery: true },
  });
  if (!owner || !owner.ownedBakery) {
    res.status(404).json({ error: "Owner not found" });
    return;
  }
  const staff = await prisma.user.findMany({
    where: { bakeryId: owner.ownedBakery.id, role: { in: [Role.SALESPERSON, Role.PRODUCTION_STAFF] } },
    orderBy: { createdAt: "desc" },
  });
  res.json(
    staff.map((s) => ({
      id: s.id,
      name: s.name,
      email: s.email,
      phone: s.phone,
      role: s.role,
      isActive: s.isActive,
    })),
  );
}

const createOwnerSchema = z.object({
  name: z.string().min(1),
  email: z.string().email(),
  phone: z.string().optional(),
  password: z.string().min(6),
  bakeryName: z.string().min(1),
  bakeryAddress: z.string().optional(),
  bakeryPhone: z.string().optional(),
  bakeryEmail: z.string().email().optional(),
});

export async function createOwner(req: Request, res: Response) {
  const parsed = createOwnerSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const { name, email, phone, password, bakeryName, bakeryAddress, bakeryPhone, bakeryEmail } =
    parsed.data;

  const existing = await prisma.user.findUnique({ where: { email } });
  if (existing) {
    res.status(409).json({ error: "A user with this email already exists" });
    return;
  }

  const passwordHash = await bcrypt.hash(password, 10);

  // One transaction, as in `register()`: a half-completed create would leave a
  // User with no Bakery that can neither be used nor re-created, because the
  // email is already taken.
  let owner;
  let bakery;
  try {
    ({ owner, bakery } = await prisma.$transaction(async (tx) => {
      const createdOwner = await tx.user.create({
        data: { name, email, phone, passwordHash, role: Role.OWNER },
      });
      const createdBakery = await tx.bakery.create({
        data: {
          name: bakeryName,
          address: bakeryAddress,
          phone: bakeryPhone,
          email: bakeryEmail,
          ownerId: createdOwner.id,
        },
      });
      await tx.user.update({ where: { id: createdOwner.id }, data: { bakeryId: createdBakery.id } });
      return { owner: createdOwner, bakery: createdBakery };
    }));
  } catch (err) {
    if (err instanceof Prisma.PrismaClientKnownRequestError && err.code === "P2002") {
      res.status(409).json({ error: "A user with this email already exists" });
      return;
    }
    throw err;
  }

  res.status(201).json({
    owner: { id: owner.id, name: owner.name, email: owner.email, isActive: owner.isActive },
    bakery,
  });
}

const updateOwnerSchema = z.object({
  name: z.string().min(1).optional(),
  phone: z.string().optional(),
  bakeryName: z.string().min(1).optional(),
  bakeryAddress: z.string().optional(),
  bakeryPhone: z.string().optional(),
});

export async function updateOwner(req: Request, res: Response) {
  const parsed = updateOwnerSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const { name, phone, bakeryName, bakeryAddress, bakeryPhone } = parsed.data;

  const owner = await prisma.user.findFirst({ where: { id: req.params.id, role: Role.OWNER } });
  if (!owner) {
    res.status(404).json({ error: "Owner not found" });
    return;
  }

  await prisma.user.update({ where: { id: owner.id }, data: { name, phone } });
  if (bakeryName || bakeryAddress || bakeryPhone) {
    await prisma.bakery.update({
      where: { ownerId: owner.id },
      data: { name: bakeryName, address: bakeryAddress, phone: bakeryPhone },
    });
  }
  res.status(204).send();
}

export async function setOwnerActive(req: Request, res: Response) {
  const { isActive } = z.object({ isActive: z.boolean() }).parse(req.body);
  const owner = await prisma.user.findFirst({ where: { id: req.params.id, role: Role.OWNER } });
  if (!owner) {
    res.status(404).json({ error: "Owner not found" });
    return;
  }
  // Deactivating the owner also locks out their entire bakery's staff.
  await prisma.$transaction([
    prisma.user.update({ where: { id: owner.id }, data: { isActive } }),
    prisma.bakery.updateMany({ where: { ownerId: owner.id }, data: { isActive } }),
    prisma.user.updateMany({ where: { bakeryId: owner.bakeryId ?? undefined }, data: { isActive } }),
  ]);
  res.json({ id: owner.id, isActive });
}

export async function resetOwnerPassword(req: Request, res: Response) {
  const { password } = z.object({ password: z.string().min(6) }).parse(req.body);
  const owner = await prisma.user.findFirst({ where: { id: req.params.id, role: Role.OWNER } });
  if (!owner) {
    res.status(404).json({ error: "Owner not found" });
    return;
  }
  const passwordHash = await bcrypt.hash(password, 10);
  await prisma.user.update({ where: { id: owner.id }, data: { passwordHash } });
  res.status(204).send();
}

const setSubscriptionSchema = z.object({
  enforceSubscription: z.boolean().optional(),
  isSubscribed: z.boolean().optional(),
  trialEndsAt: z.coerce.date().optional(),
});

/** Lets Admin exempt a specific bakery from the trial/subscription lockout
 * entirely (`enforceSubscription: false`), mark it as paid by hand (there's
 * no payment gateway wired up), or grant a manual trial extension. */
export async function setOwnerSubscription(req: Request, res: Response) {
  const parsed = setSubscriptionSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const owner = await prisma.user.findFirst({ where: { id: req.params.id, role: Role.OWNER }, include: { ownedBakery: true } });
  if (!owner || !owner.ownedBakery) {
    res.status(404).json({ error: "Owner not found" });
    return;
  }
  const updated = await prisma.bakery.update({
    where: { id: owner.ownedBakery.id },
    data: parsed.data,
  });
  res.json({
    id: owner.id,
    trialEndsAt: updated.trialEndsAt,
    isSubscribed: updated.isSubscribed,
    enforceSubscription: updated.enforceSubscription,
  });
}

const broadcastSchema = z.object({
  bakeryId: z.string().optional(),
  bakeryIds: z.array(z.string()).optional(),
  message: z.string().min(1),
});

/** Sends an arbitrary in-app notification to a specific set of bakeries
 * (`bakeryIds`), a single bakery (`bakeryId`), or every bakery at once when
 * neither is given. Reuses the existing per-bakery Notification model/list
 * rather than a new delivery mechanism -- one row per targeted bakery. */
export async function sendBroadcastNotification(req: Request, res: Response) {
  const parsed = broadcastSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const { bakeryId, bakeryIds, message } = parsed.data;

  let targetBakeryIds: string[];
  if (bakeryIds && bakeryIds.length > 0) {
    const uniqueIds = [...new Set(bakeryIds)];
    const bakeries = await prisma.bakery.findMany({ where: { id: { in: uniqueIds } }, select: { id: true } });
    if (bakeries.length !== uniqueIds.length) {
      res.status(404).json({ error: "One or more selected bakeries were not found" });
      return;
    }
    targetBakeryIds = bakeries.map((b) => b.id);
  } else if (bakeryId) {
    const bakery = await prisma.bakery.findUnique({ where: { id: bakeryId }, select: { id: true } });
    if (!bakery) {
      res.status(404).json({ error: "Bakery not found" });
      return;
    }
    targetBakeryIds = [bakery.id];
  } else {
    const bakeries = await prisma.bakery.findMany({ select: { id: true } });
    targetBakeryIds = bakeries.map((b) => b.id);
  }

  await prisma.notification.createMany({
    data: targetBakeryIds.map((id) => ({ bakeryId: id, type: "ADMIN_BROADCAST" as const, message })),
  });

  res.status(201).json({ sentTo: targetBakeryIds.length });
}

export async function deleteOwner(req: Request, res: Response) {
  const owner = await prisma.user.findFirst({
    where: { id: req.params.id, role: Role.OWNER },
    include: { ownedBakery: true },
  });
  if (!owner) {
    res.status(404).json({ error: "Owner not found" });
    return;
  }
  const bakeryId = owner.ownedBakery?.id;

  await prisma.$transaction(async (tx) => {
    if (bakeryId) {
      await tx.saleItem.deleteMany({ where: { sale: { bakeryId } } });
      await tx.sale.deleteMany({ where: { bakeryId } });
      await tx.stockBatch.deleteMany({ where: { product: { bakeryId } } });
      await tx.notification.deleteMany({ where: { bakeryId } });
      await tx.expense.deleteMany({ where: { bakeryId } });
      await tx.product.deleteMany({ where: { bakeryId } });
      await tx.category.deleteMany({ where: { bakeryId } });
      await tx.customer.deleteMany({ where: { bakeryId } });
      await tx.user.deleteMany({ where: { bakeryId, id: { not: owner.id } } });
      await tx.user.update({ where: { id: owner.id }, data: { bakeryId: null } });
      await tx.bakery.delete({ where: { id: bakeryId } });
    }
    await tx.user.delete({ where: { id: owner.id } });
  });

  res.status(204).send();
}

const TREND_DAYS = 14;

export async function getOverview(_req: Request, res: Response) {
  const [
    totalBakeries,
    activeBakeries,
    totalOwners,
    activeOwners,
    totalSalespeople,
    totalProductionStaff,
    totalCustomers,
    salesAggregate,
    dailyRows,
  ] = await Promise.all([
    prisma.bakery.count(),
    prisma.bakery.count({ where: { isActive: true } }),
    prisma.user.count({ where: { role: Role.OWNER } }),
    prisma.user.count({ where: { role: Role.OWNER, isActive: true } }),
    prisma.user.count({ where: { role: Role.SALESPERSON } }),
    prisma.user.count({ where: { role: Role.PRODUCTION_STAFF } }),
    prisma.customer.count(),
    prisma.sale.aggregate({ _count: true, _sum: { totalAmount: true } }),
    // TREND_DAYS is a fixed internal constant, not user input -- safe to
    // inline directly (Prisma's tagged-template interpolation can't be used
    // inside an INTERVAL literal, since it always binds as a query parameter).
    prisma.$queryRawUnsafe<{ day: Date; count: bigint; revenue: string | null }[]>(`
      SELECT date_trunc('day', "createdAt") AS day, COUNT(*) AS count, SUM("totalAmount") AS revenue
      FROM "Sale"
      WHERE "createdAt" >= NOW() - INTERVAL '${TREND_DAYS} days'
      GROUP BY day
      ORDER BY day ASC
    `),
  ]);

  // Fill every day in the window (including zero-sale days) so the chart
  // renders a continuous 14-day axis instead of only the days with activity.
  const byDay = new Map(dailyRows.map((r) => [r.day.toISOString().slice(0, 10), r]));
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

  res.json({
    totalBakeries,
    activeBakeries,
    totalOwners,
    activeOwners,
    totalSalespeople,
    totalProductionStaff,
    totalCustomers,
    totalSales: salesAggregate._count,
    totalRevenue: salesAggregate._sum.totalAmount ?? 0,
    salesTrend,
  });
}

const listAllCustomersQuerySchema = z.object({
  bakeryId: z.string().optional(),
  search: z.string().optional(),
  fromDate: z.coerce.date().optional(),
  toDate: z.coerce.date().optional(),
});

function buildCustomerWhere(query: { bakeryId?: string; search?: string; fromDate?: Date; toDate?: Date }) {
  const { bakeryId, search, fromDate, toDate } = query;
  return {
    ...(bakeryId ? { bakeryId } : {}),
    ...(search
      ? {
          OR: [
            { name: { contains: search, mode: "insensitive" as const } },
            { phone: { contains: search } },
            { email: { contains: search, mode: "insensitive" as const } },
          ],
        }
      : {}),
    ...(fromDate || toDate
      ? {
          createdAt: {
            ...(fromDate ? { gte: fromDate } : {}),
            // Inclusive of the whole end day, not just midnight.
            ...(toDate ? { lte: new Date(toDate.getTime() + 24 * 60 * 60 * 1000 - 1) } : {}),
          },
        }
      : {}),
  };
}

export async function listAllCustomers(req: Request, res: Response) {
  const parsed = listAllCustomersQuerySchema.safeParse(req.query);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const customers = await prisma.customer.findMany({
    where: buildCustomerWhere(parsed.data),
    include: { bakery: { select: { id: true, name: true, owner: { select: { name: true } } } } },
    orderBy: { createdAt: "desc" },
  });
  res.json(
    customers.map((c) => ({
      id: c.id,
      name: c.name,
      phone: c.phone,
      email: c.email,
      address: c.address,
      createdAt: c.createdAt,
      bakeryId: c.bakery.id,
      bakeryName: c.bakery.name,
      ownerName: c.bakery.owner.name,
    })),
  );
}

const exportQuerySchema = listAllCustomersQuerySchema.extend({
  format: z.enum(["csv", "xlsx", "pdf", "docx"]).default("csv"),
});

export async function exportCustomers(req: Request, res: Response) {
  const parsed = exportQuerySchema.safeParse(req.query);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const { format, bakeryId, search, fromDate, toDate } = parsed.data;
  const customers = await prisma.customer.findMany({
    where: buildCustomerWhere({ bakeryId, search, fromDate, toDate }),
    include: { bakery: { select: { name: true, owner: { select: { name: true } } } } },
    orderBy: { createdAt: "desc" },
  });

  const columns: ExportColumn[] = [
    { header: "Bakery", key: "bakery", width: 24 },
    { header: "Owner", key: "owner", width: 20 },
    { header: "Name", key: "name", width: 22 },
    { header: "Phone", key: "phone", width: 16 },
    { header: "Email", key: "email", width: 26 },
    { header: "Address", key: "address", width: 30 },
    { header: "Added", key: "added", width: 20 },
  ];
  const rows = customers.map((c) => ({
    bakery: c.bakery.name,
    owner: c.bakery.owner.name,
    name: c.name,
    phone: c.phone ?? "",
    email: c.email ?? "",
    address: c.address ?? "",
    added: c.createdAt.toLocaleString(),
  }));

  const filters: string[] = [];
  if (bakeryId) filters.push(`Bakery: ${customers[0]?.bakery.name ?? bakeryId}`);
  if (search) filters.push(`Search: "${search}"`);
  if (fromDate) filters.push(`From: ${fromDate.toLocaleDateString()}`);
  if (toDate) filters.push(`To: ${toDate.toLocaleDateString()}`);

  const meta: ExportMeta = {
    title: "Bakery Billing System — Customers Export",
    generatedAt: new Date(),
    filters,
    summary: [{ label: "Total customers", value: String(rows.length) }],
  };

  await sendExport(res, format, "customers", columns, rows, meta);
}

const listOwnersQuerySchema = z.object({
  search: z.string().optional(),
  isActive: z
    .enum(["true", "false"])
    .optional()
    .transform((v) => (v === undefined ? undefined : v === "true")),
});
const exportOwnersQuerySchema = listOwnersQuerySchema.extend({
  format: z.enum(["csv", "xlsx", "pdf", "docx"]).default("csv"),
});

export async function exportOwners(req: Request, res: Response) {
  const parsed = exportOwnersQuerySchema.safeParse(req.query);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const { format, search, isActive } = parsed.data;

  const owners = await prisma.user.findMany({
    where: {
      role: Role.OWNER,
      ...(isActive !== undefined ? { isActive } : {}),
      ...(search
        ? {
            OR: [
              { name: { contains: search, mode: "insensitive" as const } },
              { email: { contains: search, mode: "insensitive" as const } },
              { ownedBakery: { name: { contains: search, mode: "insensitive" as const } } },
            ],
          }
        : {}),
    },
    include: { ownedBakery: true },
    orderBy: { createdAt: "desc" },
  });

  const bakeryIds = owners.map((o) => o.ownedBakery?.id).filter((id): id is string => !!id);
  const [staffCounts, salesAggregates] = await Promise.all([
    prisma.user.groupBy({
      by: ["bakeryId", "role"],
      where: { bakeryId: { in: bakeryIds }, role: { in: [Role.SALESPERSON, Role.PRODUCTION_STAFF] } },
      _count: true,
    }),
    prisma.sale.groupBy({
      by: ["bakeryId"],
      where: { bakeryId: { in: bakeryIds } },
      _count: true,
      _sum: { totalAmount: true },
    }),
  ]);
  const staffByBakery = new Map<string, { salespersonCount: number; productionStaffCount: number }>();
  for (const row of staffCounts) {
    const entry = staffByBakery.get(row.bakeryId!) ?? { salespersonCount: 0, productionStaffCount: 0 };
    if (row.role === Role.SALESPERSON) entry.salespersonCount = row._count;
    if (row.role === Role.PRODUCTION_STAFF) entry.productionStaffCount = row._count;
    staffByBakery.set(row.bakeryId!, entry);
  }
  const salesByBakery = new Map(salesAggregates.map((row) => [row.bakeryId, row]));

  const columns: ExportColumn[] = [
    { header: "Bakery", key: "bakery", width: 24 },
    { header: "Owner", key: "owner", width: 20 },
    { header: "Email", key: "email", width: 26 },
    { header: "Phone", key: "phone", width: 16 },
    { header: "Status", key: "status", width: 12 },
    { header: "Salespeople", key: "salespeople", width: 12 },
    { header: "Production staff", key: "production", width: 14 },
    { header: "Bills", key: "bills", width: 10 },
    { header: "Revenue (₹)", key: "revenue", width: 14 },
  ];
  let totalRevenue = 0;
  let totalBills = 0;
  const rows = owners.map((owner) => {
    const bakeryId = owner.ownedBakery?.id;
    const staff = bakeryId ? staffByBakery.get(bakeryId) : undefined;
    const sales = bakeryId ? salesByBakery.get(bakeryId) : undefined;
    const revenue = Number(sales?._sum.totalAmount ?? 0);
    const bills = sales?._count ?? 0;
    totalRevenue += revenue;
    totalBills += bills;
    return {
      bakery: owner.ownedBakery?.name ?? "—",
      owner: owner.name,
      email: owner.email,
      phone: owner.phone ?? "",
      status: owner.isActive ? "Active" : "Inactive",
      salespeople: staff?.salespersonCount ?? 0,
      production: staff?.productionStaffCount ?? 0,
      bills,
      revenue: revenue.toFixed(2),
    };
  });

  const filters: string[] = [];
  if (search) filters.push(`Search: "${search}"`);
  if (isActive !== undefined) filters.push(`Status: ${isActive ? "Active only" : "Inactive only"}`);

  const meta: ExportMeta = {
    title: "Bakery Billing System — Bakery Owners Export",
    generatedAt: new Date(),
    filters,
    summary: [
      { label: "Total bakeries", value: String(rows.length) },
      { label: "Total bills", value: String(totalBills) },
      { label: "Total revenue", value: `₹${totalRevenue.toFixed(2)}` },
    ],
  };

  await sendExport(res, format, "owners", columns, rows, meta);
}

async function sendExport(
  res: Response,
  format: ExportFormat,
  baseName: string,
  columns: ExportColumn[],
  rows: Record<string, unknown>[],
  meta: ExportMeta,
) {
  const content = await buildExport(format, columns, rows, meta);
  res.setHeader("Content-Type", contentTypeFor(format));
  res.setHeader("Content-Disposition", `attachment; filename="${baseName}.${format}"`);
  res.send(content);
}
