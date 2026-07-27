import { createApp } from "./app";
import { env } from "./config/env";
import { seedAdmin } from "../prisma/seed";

async function main() {
  await seedAdmin();
  const app = createApp();
  app.listen(env.port, () => {
    // eslint-disable-next-line no-console
    console.log(`Backend listening on http://localhost:${env.port}`);
  });
}

main().catch((err) => {
  // eslint-disable-next-line no-console
  console.error("Fatal startup error:", err);
  process.exit(1);
});
