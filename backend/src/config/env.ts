import "dotenv/config";

function required(name: string): string {
  const value = process.env[name];
  if (!value) throw new Error(`Missing required env var: ${name}`);
  return value;
}

export const env = {
  port: Number(process.env.PORT ?? 4000),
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
};
