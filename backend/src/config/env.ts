import "dotenv/config";

function required(name: string): string {
  const value = process.env[name];
  if (!value) throw new Error(`Missing required env var: ${name}`);
  return value;
}

export const env = {
  port: Number(process.env.PORT ?? 4000),
  // Interface to bind. Defaults to all interfaces (required inside Docker,
  // where the container's published port is what the host talks to); set
  // HOST=127.0.0.1 on a bare-metal/systemd deploy so only the local nginx
  // reverse proxy can reach the process and the port isn't public.
  host: process.env.HOST ?? "0.0.0.0",
  databaseUrl: required("DATABASE_URL"),
  jwtAccessSecret: required("JWT_ACCESS_SECRET"),
  jwtRefreshSecret: required("JWT_REFRESH_SECRET"),
  jwtAccessExpiresIn: process.env.JWT_ACCESS_EXPIRES_IN ?? "15m",
  jwtRefreshExpiresIn: process.env.JWT_REFRESH_EXPIRES_IN ?? "30d",
  adminSeedName: process.env.ADMIN_SEED_NAME ?? "Main Admin",
  adminSeedEmail: process.env.ADMIN_SEED_EMAIL ?? "admin@bakery.in",
  adminSeedPassword: process.env.ADMIN_SEED_PASSWORD,
  uploadsDir: process.env.UPLOADS_DIR ?? "uploads",
  geminiApiKey: process.env.GEMINI_API_KEY,
  // "Continue with Google" -- the OAuth Client ID from Google Cloud Console
  // (Web application type; also used as the Android/iOS "server client ID"
  // so the same backend can verify tokens from every platform). Sign-in is
  // disabled (auth.controller.ts rejects it with a clear error) until this
  // is set.
  googleClientId: process.env.GOOGLE_CLIENT_ID,
  // Comma-separated browser origins allowed to call this API, e.g.
  // "https://bakery.dofida.in". Only browsers enforce CORS, so this does not
  // affect the mobile app -- native Dio requests send no Origin header and are
  // always allowed. Leave unset to allow every origin (fine for local dev,
  // not for production).
  corsOrigins: (process.env.CORS_ORIGINS ?? "")
    .split(",")
    .map((o) => o.trim())
    .filter(Boolean),
};
