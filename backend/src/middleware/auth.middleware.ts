import { Request, Response, NextFunction } from "express";
import { Role } from "@prisma/client";
import { verifyAccessToken, AccessTokenPayload } from "../utils/jwt";
import { prisma } from "../config/prisma";

declare global {
  // eslint-disable-next-line @typescript-eslint/no-namespace
  namespace Express {
    interface Request {
      user?: AccessTokenPayload;
    }
  }
}

export function requireAuth(req: Request, res: Response, next: NextFunction) {
  const header = req.headers.authorization;
  if (!header?.startsWith("Bearer ")) {
    res.status(401).json({ error: "Missing bearer token" });
    return;
  }
  try {
    req.user = verifyAccessToken(header.slice("Bearer ".length));
    next();
  } catch {
    res.status(401).json({ error: "Invalid or expired token" });
  }
}

/** Attaches req.user if a valid bearer token is present, but never rejects the request. */
export function optionalAuth(req: Request, _res: Response, next: NextFunction) {
  const header = req.headers.authorization;
  if (header?.startsWith("Bearer ")) {
    try {
      req.user = verifyAccessToken(header.slice("Bearer ".length));
    } catch {
      // ignore — request proceeds unauthenticated
    }
  }
  next();
}

/** Gates a route to one or more roles. Must run after requireAuth. */
export function requireRole(...roles: Role[]) {
  return (req: Request, res: Response, next: NextFunction) => {
    if (!req.user || !roles.includes(req.user.role)) {
      res.status(403).json({ error: "Forbidden" });
      return;
    }
    next();
  };
}

/** Blocks write actions once a bakery's trial has lapsed and no one has
 * subscribed -- read (GET) endpoints are unaffected, and Admin (no
 * bakeryId) is always exempt. Looked up fresh from the DB rather than from
 * the JWT payload, since a trial can expire mid-session and the token
 * itself carries no subscription claims. Must run after requireAuth. */
export async function blockIfSubscriptionLocked(req: Request, res: Response, next: NextFunction) {
  const bakeryId = req.user?.bakeryId;
  if (!bakeryId) {
    next();
    return;
  }
  const bakery = await prisma.bakery.findUnique({
    where: { id: bakeryId },
    select: { enforceSubscription: true, isSubscribed: true, trialEndsAt: true },
  });
  const locked = !!bakery && bakery.enforceSubscription && !bakery.isSubscribed && bakery.trialEndsAt < new Date();
  if (locked) {
    res.status(402).json({
      error: "Your free trial has ended. Contact plantparkgroup@gmail.com to activate your subscription.",
    });
    return;
  }
  next();
}
