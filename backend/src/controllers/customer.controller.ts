import { Request, Response } from "express";
import { z } from "zod";
import { Role } from "@prisma/client";
import { prisma } from "../config/prisma";

function resolveBakeryId(req: Request): string | null {
  if (req.user!.role === Role.ADMIN) return (req.query.bakeryId as string) ?? null;
  return req.user!.bakeryId;
}

export async function listCustomers(req: Request, res: Response) {
  const bakeryId = resolveBakeryId(req);
  if (!bakeryId) {
    res.status(400).json({ error: "bakeryId is required" });
    return;
  }
  const search = req.query.search as string | undefined;
  const customers = await prisma.customer.findMany({
    where: {
      bakeryId,
      ...(search
        ? {
            OR: [
              { name: { contains: search, mode: "insensitive" as const } },
              { phone: { contains: search } },
            ],
          }
        : {}),
    },
    orderBy: { createdAt: "desc" },
  });
  res.json(customers);
}

export async function getCustomer(req: Request, res: Response) {
  const bakeryId = resolveBakeryId(req);
  const customer = await prisma.customer.findFirst({
    where: { id: req.params.id, bakeryId: bakeryId ?? undefined },
  });
  if (!customer) {
    res.status(404).json({ error: "Customer not found" });
    return;
  }
  const sales = await prisma.sale.findMany({
    where: { customerId: customer.id },
    include: { items: { include: { product: { select: { name: true } } } } },
    orderBy: { createdAt: "desc" },
  });
  res.json({ ...customer, sales });
}

const createCustomerSchema = z.object({
  name: z.string().min(1),
  phone: z.string().optional(),
  email: z.string().email().optional(),
  address: z.string().optional(),
});

export async function createCustomer(req: Request, res: Response) {
  const parsed = createCustomerSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const bakeryId = resolveBakeryId(req);
  if (!bakeryId) {
    res.status(400).json({ error: "bakeryId is required" });
    return;
  }
  const customer = await prisma.customer.create({ data: { ...parsed.data, bakeryId } });
  res.status(201).json(customer);
}

const updateCustomerSchema = createCustomerSchema.partial();

export async function updateCustomer(req: Request, res: Response) {
  const parsed = updateCustomerSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const bakeryId = resolveBakeryId(req);
  const customer = await prisma.customer.findFirst({
    where: { id: req.params.id, bakeryId: bakeryId ?? undefined },
  });
  if (!customer) {
    res.status(404).json({ error: "Customer not found" });
    return;
  }
  const updated = await prisma.customer.update({ where: { id: customer.id }, data: parsed.data });
  res.json(updated);
}

/** Owner/Admin-only -- gated by requireRole in the router. Their past sales
 * aren't deleted, just detached (Sale.customerId -> SetNull), so billing
 * history and revenue totals stay intact. */
export async function deleteCustomer(req: Request, res: Response) {
  const bakeryId = resolveBakeryId(req);
  const customer = await prisma.customer.findFirst({
    where: { id: req.params.id, bakeryId: bakeryId ?? undefined },
  });
  if (!customer) {
    res.status(404).json({ error: "Customer not found" });
    return;
  }
  await prisma.customer.delete({ where: { id: customer.id } });
  res.status(204).send();
}
