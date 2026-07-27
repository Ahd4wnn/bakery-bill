import { Request, Response } from "express";
import bcrypt from "bcrypt";
import { z } from "zod";
import { Role } from "@prisma/client";
import { prisma } from "../config/prisma";

const STAFF_ROLES = [Role.SALESPERSON, Role.PRODUCTION_STAFF] as const;

export async function listStaff(req: Request, res: Response) {
  const staff = await prisma.user.findMany({
    where: { bakeryId: req.user!.bakeryId, role: { in: STAFF_ROLES as unknown as Role[] } },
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

const createStaffSchema = z.object({
  name: z.string().min(1),
  email: z.string().email(),
  phone: z.string().optional(),
  password: z.string().min(6),
  role: z.enum([Role.SALESPERSON, Role.PRODUCTION_STAFF]),
});

export async function createStaff(req: Request, res: Response) {
  const parsed = createStaffSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const { name, email, phone, password, role } = parsed.data;

  const existing = await prisma.user.findUnique({ where: { email } });
  if (existing) {
    res.status(409).json({ error: "A user with this email already exists" });
    return;
  }

  const passwordHash = await bcrypt.hash(password, 10);
  const staff = await prisma.user.create({
    data: {
      name,
      email,
      phone,
      passwordHash,
      role,
      bakeryId: req.user!.bakeryId,
      createdById: req.user!.sub,
    },
  });

  res.status(201).json({
    id: staff.id,
    name: staff.name,
    email: staff.email,
    phone: staff.phone,
    role: staff.role,
    isActive: staff.isActive,
  });
}

async function findOwnStaff(req: Request, id: string) {
  return prisma.user.findFirst({
    where: { id, bakeryId: req.user!.bakeryId, role: { in: STAFF_ROLES as unknown as Role[] } },
  });
}

const updateStaffSchema = z.object({
  name: z.string().min(1).optional(),
  phone: z.string().optional(),
});

export async function updateStaff(req: Request, res: Response) {
  const parsed = updateStaffSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const staff = await findOwnStaff(req, req.params.id);
  if (!staff) {
    res.status(404).json({ error: "Staff member not found" });
    return;
  }
  const updated = await prisma.user.update({ where: { id: staff.id }, data: parsed.data });
  res.json({
    id: updated.id,
    name: updated.name,
    email: updated.email,
    phone: updated.phone,
    role: updated.role,
    isActive: updated.isActive,
  });
}

export async function setStaffActive(req: Request, res: Response) {
  const { isActive } = z.object({ isActive: z.boolean() }).parse(req.body);
  const staff = await findOwnStaff(req, req.params.id);
  if (!staff) {
    res.status(404).json({ error: "Staff member not found" });
    return;
  }
  await prisma.user.update({ where: { id: staff.id }, data: { isActive } });
  res.json({ id: staff.id, isActive });
}

export async function resetStaffPassword(req: Request, res: Response) {
  const { password } = z.object({ password: z.string().min(6) }).parse(req.body);
  const staff = await findOwnStaff(req, req.params.id);
  if (!staff) {
    res.status(404).json({ error: "Staff member not found" });
    return;
  }
  const passwordHash = await bcrypt.hash(password, 10);
  await prisma.user.update({ where: { id: staff.id }, data: { passwordHash } });
  res.status(204).send();
}

export async function deleteStaff(req: Request, res: Response) {
  const staff = await findOwnStaff(req, req.params.id);
  if (!staff) {
    res.status(404).json({ error: "Staff member not found" });
    return;
  }
  const saleCount = await prisma.sale.count({ where: { salespersonId: staff.id } });
  if (saleCount > 0) {
    res.status(409).json({ error: "This staff member has sales history and can't be deleted. Deactivate instead." });
    return;
  }
  await prisma.user.delete({ where: { id: staff.id } });
  res.status(204).send();
}
