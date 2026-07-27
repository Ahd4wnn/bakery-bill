import { Request, Response } from "express";
import { z } from "zod";
import { prisma } from "../config/prisma";

function serializeBakery(bakery: {
  id: string;
  name: string;
  address: string | null;
  phone: string | null;
  email: string | null;
  upiId: string | null;
  gstEnabled: boolean;
  gstRate: unknown;
  trialEndsAt: Date;
  isSubscribed: boolean;
  enforceSubscription: boolean;
}) {
  const locked = bakery.enforceSubscription && !bakery.isSubscribed && bakery.trialEndsAt < new Date();
  return {
    id: bakery.id,
    name: bakery.name,
    address: bakery.address,
    phone: bakery.phone,
    email: bakery.email,
    upiId: bakery.upiId,
    gstEnabled: bakery.gstEnabled,
    gstRate: bakery.gstRate,
    trialEndsAt: bakery.trialEndsAt,
    isSubscribed: bakery.isSubscribed,
    enforceSubscription: bakery.enforceSubscription,
    subscriptionLocked: locked,
  };
}

/** Any signed-in staff member of a bakery can read its details -- e.g. the
 * UPI ID is needed by Salesperson/Production checkout, not just the Owner. */
export async function getMyBakery(req: Request, res: Response) {
  const bakery = await prisma.bakery.findUnique({ where: { id: req.user!.bakeryId! } });
  if (!bakery) {
    res.status(404).json({ error: "Bakery not found" });
    return;
  }
  res.json(serializeBakery(bakery));
}

const updateBakerySchema = z.object({
  name: z.string().min(1).optional(),
  address: z.string().optional(),
  phone: z.string().optional(),
  email: z.string().email().optional().or(z.literal("")),
  upiId: z.string().optional(),
  gstEnabled: z.boolean().optional(),
  gstRate: z.coerce.number().min(0).max(100).optional(),
});

/** Editing is Owner-only -- gated by requireRole in the router. */
export async function updateMyBakery(req: Request, res: Response) {
  const parsed = updateBakerySchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const updated = await prisma.bakery.update({
    where: { id: req.user!.bakeryId! },
    data: parsed.data,
  });
  res.json(serializeBakery(updated));
}
