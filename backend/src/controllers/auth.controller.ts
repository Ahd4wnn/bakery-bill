import crypto from "crypto";
import { Request, Response } from "express";
import bcrypt from "bcrypt";
import { z } from "zod";
import { Prisma, Role } from "@prisma/client";
import { OAuth2Client } from "google-auth-library";
import { env } from "../config/env";
import { prisma } from "../config/prisma";
import { signAccessToken, signRefreshToken, verifyRefreshToken } from "../utils/jwt";

const TRIAL_DAYS = 30;
const googleClient = env.googleClientId ? new OAuth2Client(env.googleClientId) : null;

function serializeUser(user: {
  id: string;
  name: string;
  email: string;
  role: string;
  bakeryId: string | null;
  bakery?: { name: string } | null;
}) {
  return {
    id: user.id,
    name: user.name,
    email: user.email,
    role: user.role,
    bakeryId: user.bakeryId,
    bakeryName: user.bakery?.name ?? null,
  };
}

const loginSchema = z.object({
  email: z.string().email(),
  password: z.string().min(1),
});

export async function login(req: Request, res: Response) {
  const parsed = loginSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const { email, password } = parsed.data;

  const user = await prisma.user.findUnique({ where: { email }, include: { bakery: true } });
  if (!user || !user.isActive) {
    res.status(401).json({ error: "Invalid email or password" });
    return;
  }

  const valid = await bcrypt.compare(password, user.passwordHash);
  if (!valid) {
    res.status(401).json({ error: "Invalid email or password" });
    return;
  }

  const accessToken = signAccessToken({ sub: user.id, role: user.role, bakeryId: user.bakeryId });
  const refreshToken = signRefreshToken(user.id);

  res.json({ accessToken, refreshToken, user: serializeUser(user) });
}

const registerSchema = z.object({
  name: z.string().min(1),
  email: z.string().email(),
  phone: z.string().optional(),
  password: z.string().min(6),
  bakeryName: z.string().min(1),
  bakeryAddress: z.string().optional(),
  bakeryPhone: z.string().optional(),
  bakeryEmail: z.string().email().optional(),
});

/** Public self-serve signup -- anyone downloading the app can create a
 * bakery account directly, with a 30-day trial that starts immediately.
 * Mirrors the Admin-only `createOwner` flow (same create-User-then-Bakery
 * shape), but is reachable without auth and logs the new owner straight in
 * so they land in the app right away. */
export async function register(req: Request, res: Response) {
  const parsed = registerSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const { name, email, phone, password, bakeryName, bakeryAddress, bakeryPhone, bakeryEmail } = parsed.data;

  const existing = await prisma.user.findUnique({ where: { email } });
  if (existing) {
    res.status(409).json({ error: "A user with this email already exists" });
    return;
  }

  const passwordHash = await bcrypt.hash(password, 10);
  const trialEndsAt = new Date(Date.now() + TRIAL_DAYS * 24 * 60 * 60 * 1000);

  // All three writes in one transaction: a signup that fails partway used to
  // leave a User with no Bakery behind, which both blocked the retry with
  // "email already exists" and let the orphan log in to an unusable account.
  let updatedOwner;
  try {
    updatedOwner = await prisma.$transaction(async (tx) => {
      const owner = await tx.user.create({
        data: { name, email, phone, passwordHash, role: Role.OWNER },
      });
      const bakery = await tx.bakery.create({
        data: {
          name: bakeryName,
          address: bakeryAddress,
          phone: bakeryPhone,
          email: bakeryEmail,
          ownerId: owner.id,
          trialEndsAt,
          enforceSubscription: true,
        },
      });
      return tx.user.update({
        where: { id: owner.id },
        data: { bakeryId: bakery.id },
        include: { bakery: true },
      });
    });
  } catch (err) {
    // Two signups racing on the same email both pass the check above; the
    // unique index is what actually decides, so report that as a conflict
    // rather than a server error.
    if (err instanceof Prisma.PrismaClientKnownRequestError && err.code === "P2002") {
      res.status(409).json({ error: "A user with this email already exists" });
      return;
    }
    throw err;
  }

  const accessToken = signAccessToken({ sub: updatedOwner.id, role: updatedOwner.role, bakeryId: updatedOwner.bakeryId });
  const refreshToken = signRefreshToken(updatedOwner.id);

  res.status(201).json({ accessToken, refreshToken, user: serializeUser(updatedOwner) });
}

const googleAuthSchema = z.object({
  idToken: z.string().min(1),
  // Only needed the first time a brand-new email signs in with Google --
  // mirrors `registerSchema` for the bakery side, since Google only gives us
  // the person's name/email, never a bakery.
  bakeryName: z.string().min(1).optional(),
  bakeryAddress: z.string().optional(),
  bakeryPhone: z.string().optional(),
  bakeryEmail: z.string().email().optional(),
});

/** "Continue with Google" -- verifies the ID token the client got from
 * Google Sign-In, then either logs an already-linked/known-email user in,
 * or self-registers a brand-new bakery + Owner exactly like `register()`
 * (30-day enforced trial), skipping the password field entirely. */
export async function googleAuth(req: Request, res: Response) {
  if (!googleClient) {
    res.status(503).json({ error: "Google sign-in is not configured on this server yet" });
    return;
  }

  const parsed = googleAuthSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }
  const { idToken, bakeryName, bakeryAddress, bakeryPhone, bakeryEmail } = parsed.data;

  let payload;
  try {
    const ticket = await googleClient.verifyIdToken({ idToken, audience: env.googleClientId });
    payload = ticket.getPayload();
  } catch {
    res.status(401).json({ error: "Invalid or expired Google sign-in" });
    return;
  }
  if (!payload?.email || !payload.email_verified || !payload.sub) {
    res.status(401).json({ error: "Google account has no verified email" });
    return;
  }
  const { sub: googleId, email, name } = payload;

  let user = await prisma.user.findUnique({ where: { googleId }, include: { bakery: true } });

  if (!user) {
    const existingByEmail = await prisma.user.findUnique({ where: { email }, include: { bakery: true } });
    if (existingByEmail) {
      // Same person signing in with Google for the first time -- link it.
      user = await prisma.user.update({
        where: { id: existingByEmail.id },
        data: { googleId },
        include: { bakery: true },
      });
    }
  }

  if (!user) {
    // Brand-new account: needs bakery details to complete self-registration.
    if (!bakeryName) {
      res.status(422).json({ error: "NEEDS_BAKERY_DETAILS", message: "Tell us about your bakery to finish signing up" });
      return;
    }
    const randomPasswordHash = await bcrypt.hash(crypto.randomUUID(), 10);
    const trialEndsAt = new Date(Date.now() + TRIAL_DAYS * 24 * 60 * 60 * 1000);

    // Transactional for the same reason as `register()` -- a partial failure
    // here would strand a Google-linked User with no Bakery, and that account
    // can never be re-registered because the googleId is already taken.
    user = await prisma.$transaction(async (tx) => {
      const owner = await tx.user.create({
        data: { name: name ?? bakeryName, email, passwordHash: randomPasswordHash, googleId, role: Role.OWNER },
      });
      const bakery = await tx.bakery.create({
        data: {
          name: bakeryName,
          address: bakeryAddress,
          phone: bakeryPhone,
          email: bakeryEmail,
          ownerId: owner.id,
          trialEndsAt,
          enforceSubscription: true,
        },
      });
      return tx.user.update({
        where: { id: owner.id },
        data: { bakeryId: bakery.id },
        include: { bakery: true },
      });
    });
  }

  if (!user.isActive) {
    res.status(401).json({ error: "This account has been deactivated" });
    return;
  }

  const accessToken = signAccessToken({ sub: user.id, role: user.role, bakeryId: user.bakeryId });
  const refreshToken = signRefreshToken(user.id);
  res.status(200).json({ accessToken, refreshToken, user: serializeUser(user) });
}

const refreshSchema = z.object({ refreshToken: z.string().min(1) });

export async function refresh(req: Request, res: Response) {
  const parsed = refreshSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten() });
    return;
  }

  try {
    const { sub } = verifyRefreshToken(parsed.data.refreshToken);
    const user = await prisma.user.findUnique({ where: { id: sub } });
    if (!user || !user.isActive) {
      res.status(401).json({ error: "Invalid refresh token" });
      return;
    }
    const accessToken = signAccessToken({ sub: user.id, role: user.role, bakeryId: user.bakeryId });
    res.json({ accessToken });
  } catch {
    res.status(401).json({ error: "Invalid or expired refresh token" });
  }
}

export async function me(req: Request, res: Response) {
  const user = await prisma.user.findUnique({
    where: { id: req.user!.sub },
    include: { bakery: true },
  });
  if (!user) {
    res.status(404).json({ error: "User not found" });
    return;
  }
  res.json(serializeUser(user));
}
