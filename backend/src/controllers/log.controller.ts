import { Request, Response } from "express";
import { z } from "zod";
import { prisma } from "../config/prisma";
import { logError } from "../services/log.service";

export async function listLogs(_req: Request, res: Response) {
  const logs = await prisma.errorLog.findMany({ orderBy: { createdAt: "desc" }, take: 200 });
  res.json(logs);
}

export async function clearLogs(_req: Request, res: Response) {
  await prisma.errorLog.deleteMany({});
  res.status(204).send();
}

const clientErrorSchema = z.object({
  message: z.string().min(1),
  stack: z.string().optional(),
  context: z.unknown().optional(),
});

/** Public — the frontend's global error hook reports here even for logged-out users. */
export async function reportClientError(req: Request, res: Response) {
  const parsed = clientErrorSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  await logError({
    source: "client",
    message: parsed.data.message,
    stack: parsed.data.stack,
    context: parsed.data.context,
    userId: req.user?.sub,
    bakeryId: req.user?.bakeryId ?? undefined,
  });
  res.status(204).send();
}
