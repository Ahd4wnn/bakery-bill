import { Request, Response } from "express";
import { z } from "zod";
import { askSupportChat } from "../services/ai.service";

const chatSchema = z.object({
  message: z.string().min(1),
  history: z.array(z.object({ role: z.enum(["user", "model"]), text: z.string() })).default([]),
});

export async function chat(req: Request, res: Response) {
  const parsed = chatSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  try {
    const reply = await askSupportChat(parsed.data.message, parsed.data.history);
    res.json({ reply });
  } catch (err) {
    res.status(503).json({ error: err instanceof Error ? err.message : "AI chat is unavailable right now" });
  }
}
