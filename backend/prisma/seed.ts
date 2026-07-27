import bcrypt from "bcrypt";
import { Role } from "@prisma/client";
import { prisma } from "../src/config/prisma";
import { env } from "../src/config/env";

/**
 * Idempotent: only creates the admin if no user with that email already exists, so
 * re-running this on every server start never overwrites a live admin's password hash.
 */
export async function seedAdmin(): Promise<void> {
  if (!env.adminSeedPassword) return;

  const existing = await prisma.user.findUnique({ where: { email: env.adminSeedEmail } });
  if (existing) return;

  const passwordHash = await bcrypt.hash(env.adminSeedPassword, 10);
  await prisma.user.create({
    data: {
      name: env.adminSeedName,
      email: env.adminSeedEmail,
      passwordHash,
      role: Role.ADMIN,
    },
  });
  // eslint-disable-next-line no-console
  console.log(`Seeded admin user: ${env.adminSeedEmail}`);
}

if (require.main === module) {
  seedAdmin()
    .then(() => process.exit(0))
    .catch((err) => {
      // eslint-disable-next-line no-console
      console.error(err);
      process.exit(1);
    });
}
