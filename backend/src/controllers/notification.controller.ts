import { Request, Response } from "express";
import { prisma } from "../config/prisma";

export async function listNotifications(req: Request, res: Response) {
  const bakeryId = req.user!.bakeryId;
  if (!bakeryId) {
    res.status(400).json({ error: "No bakery associated with this account" });
    return;
  }
  const notifications = await prisma.notification.findMany({
    where: { bakeryId },
    include: { product: { select: { id: true, name: true } } },
    orderBy: { createdAt: "desc" },
    take: 100,
  });
  res.json(notifications);
}

export async function markNotificationRead(req: Request, res: Response) {
  const bakeryId = req.user!.bakeryId;
  const notification = await prisma.notification.findFirst({
    where: { id: req.params.id, bakeryId: bakeryId ?? undefined },
  });
  if (!notification) {
    res.status(404).json({ error: "Notification not found" });
    return;
  }
  await prisma.notification.update({ where: { id: notification.id }, data: { isRead: true } });
  res.status(204).send();
}
