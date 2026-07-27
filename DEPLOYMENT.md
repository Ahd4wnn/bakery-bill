# Deployment

## Local development

```bash
# Backend
cd backend
npm install
npx prisma generate
npm run dev          # http://localhost:4000

# Frontend (web)
cd frontend
flutter pub get
flutter run -d chrome
```

## Production (VPS, e.g. Hostinger)

1. **Postgres**: install locally or use a managed instance; create `bakery_billing` DB and a `bakery_user` role.
2. **Backend**:
   ```bash
   cd backend
   npm ci
   npx prisma migrate deploy
   npm run build
   ```
   Run via the provided `deploy/bakery-backend.service` systemd unit (copy to
   `/etc/systemd/system/`, `systemctl enable --now bakery-backend`), or via
   `docker-compose up -d` using the root `docker-compose.yml`.
3. **Frontend (web)**:
   ```bash
   cd frontend
   flutter build web --release
   ```
   Copy `frontend/build/web` to `/var/www/bakery-billing/web` and use
   `deploy/nginx-frontend.conf`.
4. **Nginx**: use `deploy/nginx-backend.conf` (reverse proxy to the Node
   process on :4000) and `deploy/nginx-frontend.conf` (static web build),
   then `certbot --nginx` for HTTPS on both server blocks.
5. **Android**: `flutter build apk --release` (requires a release keystore —
   see `frontend/android/key.properties`, not committed to source control).

## Environment variables

See `backend/.env.example`. Required: `DATABASE_URL`, `JWT_ACCESS_SECRET`,
`JWT_REFRESH_SECRET`, `ADMIN_SEED_EMAIL`/`ADMIN_SEED_PASSWORD` (first-run
only — the seed is idempotent and never overwrites an existing admin),
`GEMINI_API_KEY` (AI help chatbot).

## "Continue with Google" setup

Google sign-in on the registration screen is fully wired in code but stays
disabled until you provide real credentials from
[Google Cloud Console → Credentials](https://console.cloud.google.com/apis/credentials):

1. Create an **OAuth 2.0 Client ID** of type **Web application** (this one
   Client ID is reused across platforms as the token *audience* — you don't
   need a separate backend client). Add your web origin(s) to
   "Authorized JavaScript origins".
2. **Backend**: set `GOOGLE_CLIENT_ID` in `backend/.env` to that Web Client
   ID. Sign-in requests return `503` until this is set
   (`backend/src/controllers/auth.controller.ts`).
3. **Frontend — Web**: add
   `<meta name="google-signin-client_id" content="YOUR_CLIENT_ID.apps.googleusercontent.com">`
   to `frontend/web/index.html`'s `<head>`, and build/run with
   `--dart-define=GOOGLE_CLIENT_ID=YOUR_CLIENT_ID.apps.googleusercontent.com`.
4. **Frontend — Android**: create an additional OAuth Client ID of type
   **Android**, using `applicationId` `com.bakerybilling.bakery_billing`
   (`frontend/android/app/build.gradle.kts`) and your release/debug keystore's
   SHA-1. Download `google-services.json` from Firebase/Cloud Console into
   `frontend/android/app/`. The Web Client ID from step 1 still goes in
   `--dart-define=GOOGLE_CLIENT_ID=...` at build time (used as
   `serverClientId` so Android issues an ID token our backend can verify).
5. **Frontend — iOS**: create an OAuth Client ID of type **iOS** with the
   bundle ID, add the resulting reversed-client-id URL scheme to
   `frontend/ios/Runner/Info.plist`, and pass the same
   `--dart-define=GOOGLE_CLIENT_ID=...` at build time.

Until these are in place, the "Continue with Google" button on the register
screen will surface "Google sign-in is not configured on this server yet"
from the backend — the password signup flow is unaffected.
