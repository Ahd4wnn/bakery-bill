import { NextFunction, Request, Response } from "express";
import { ZodError } from "zod";
import { logError } from "../services/log.service";

const SECRET_KEYS = /^(password|newPassword|currentPassword|passwordHash|token|accessToken|refreshToken|idToken|authorization|secret|apiKey)$/i;

/** Request bodies land in the ErrorLog table verbatim, so a failure on
 * /auth/login or /auth/register would otherwise persist the user's plaintext
 * password to the database. Replace the values of known-sensitive keys. */
function redactSecrets(value: unknown, depth = 0): unknown {
  if (depth > 4 || value === null || typeof value !== "object") return value;
  if (Array.isArray(value)) return value.map((v) => redactSecrets(v, depth + 1));
  const out: Record<string, unknown> = {};
  for (const [k, v] of Object.entries(value as Record<string, unknown>)) {
    out[k] = SECRET_KEYS.test(k) ? "[REDACTED]" : redactSecrets(v, depth + 1);
  }
  return out;
}

/** Central error handler — must be registered last. Logs to ErrorLog and never leaks stacks to clients. */
export function errorHandler(err: unknown, req: Request, res: Response, _next: NextFunction) {
  if (err instanceof ZodError) {
    res.status(400).json({ error: err.flatten() });
    return;
  }

  const message = err instanceof Error ? err.message : "Unknown error";
  const stack = err instanceof Error ? err.stack : undefined;

  void logError({
    source: `${req.method} ${req.path}`,
    message,
    stack,
    userId: req.user?.sub,
    bakeryId: req.user?.bakeryId ?? undefined,
    context: { body: redactSecrets(req.body), query: redactSecrets(req.query) },
  });

  // eslint-disable-next-line no-console
  console.error(err);
  res.status(500).json({ error: "Something went wrong. Please try again." });
}
