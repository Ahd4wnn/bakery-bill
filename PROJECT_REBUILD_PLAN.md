# Bakery Billing System — Project Rebuild Plan

> **Context**: The original project folder (`~/AndroidStudioProjects/BAKERYBILLINGSYSTEM`) was
> permanently deleted (including emptied Trash). This document reconstructs the full project
> from conversation history plus forensic recovery. It is the source of truth for the rebuild.
>
> **Critical recovered asset**: the PostgreSQL database (`bakery_billing`) was **never deleted** —
> it's a separate local service and is still running with all real schema and data intact. The
> schema in this document was pulled directly from the live database via `pg_dump`, not
> reconstructed from memory, so it is 100% accurate. Only the application source code
> (backend TypeScript, Flutter/Dart app, configs) needs rebuilding.

## 1. Project Overview

A multi-tenant bakery billing/POS system with four roles:

- **Admin** (platform operator) — onboards bakery owners, views platform-wide stats, cross-bakery
  customer directory with CSV export, error logs.
- **Owner** (bakery owner) — full control of their bakery: staff, products, categories, billing,
  sales history, customers, expenses, analytics. Some owners run solo without production staff,
  so the Owner dashboard includes full billing + catalog management, not just oversight.
- **Production Staff** — manages products/categories/stock batches, and can also bill customers
  (Billing + Bill History tabs) — bakeries without a separate sales role rely on this.
- **Salesperson** — front-counter billing: New Sale, Customers, sales History. Optimized for
  speed and large touch targets (busy counter, potentially elderly staff).

Backend: Node.js + Express + TypeScript + Prisma ORM + PostgreSQL.
Frontend: Flutter (Android + Web), Riverpod for state management.

## 2. Features (recovered from conversation + DB evidence)

- JWT auth (access + refresh tokens), role- and bakery-scoped middleware, admin seed script.
- Admin: owner onboarding/deactivation/password-reset/delete, platform overview stats,
  cross-bakery customer list with search/filter + CSV export, error log viewer.
- Owner-scoped staff CRUD (salesperson / production staff), reactivate/reset-password/delete.
- Category CRUD; Product CRUD with image upload, active/inactive + reorder threshold + barcode.
- Stock batches (mfg/exp dates, FEFO consumption), manual stock adjustment, low-stock /
  out-of-stock / expiring-soon notifications.
- Billing (Sale creation) — server-authoritative pricing/stock, atomic per-bakery invoice
  sequence, FEFO batch consumption inside a DB transaction. Payment methods: CASH, CARD, UPI,
  OTHER, UPI_CASH (split), DUE (amountPaid tracked separately from totalAmount, supporting
  partial/deferred payment). Idempotent via `clientRequestId` (safe client retries).
  Sales history + expenses CRUD.
- Frontend: POS billing screen (cart, customer phone-match/create, checkout sheet with payment
  chips + split cash/UPI amounts), enlarged/accessible touch targets for the New Sale flow
  (whole-row tap-to-add, large fonts/buttons) for busy-counter use.
- Receipt/invoice PDF generation + printing; barcode/QR product label generator + printing
  (QR encodes bakery/product/mfgDate/expDate/productId as scannable text).
- Camera QR scanner (mobile_scanner) to scan a product label straight into the cart.
- Voice search (speech_to_text) on the Products search bar.
- Offline-first billing: local SQLite outbox for pending sales/customers when offline,
  read-through cache for products/customers, background sync engine that replays queued sales
  through the same server endpoints once connectivity returns (idempotent via clientRequestId).
  Sales History surfaces pending/failed rows with retry/discard.
- Notifications (low/out-of-stock, expiring-soon) surfaced to Owner.
- Settings: staff management, Bluetooth connected-devices pairing UI (barcode scanner / label
  printer), Help & Support AI chatbot, language switcher (i18n infra).
- AI help chatbot (Google Gemini, `gemini-flash-lite-latest`) answering "how do I do X in the
  app" questions from a system prompt describing the current UI per role.
- Global error logging: backend middleware captures unhandled errors + accepts client-reported
  errors; Admin Logs tab lists/clears them.
- Owner dashboard: 7 tabs grouped Sales-side (Overview, New Sale, Sales, Customers) then
  Production-side (Products, Categories, Expenses) — Owner has full billing AND full catalog
  management (for owners without separate staff).
- Admin dashboard: 4 tabs (Overview, Owners, Customers, Logs).
- Production Unit dashboard: 4 tabs (Products, Categories, Billing, Bill History).
- Salesperson dashboard: 3 tabs (New Sale, Customers, History).
- Tablet-responsive layout (`BoundedContent` max-width wrapper), custom app icon/adaptive icon.
- Play Store release prep: app signing, versioning, permissions, privacy policy.
- Deployment: Docker/nginx/systemd for backend, nginx static serving for Flutter web build.

## 3. Architecture

```
┌─────────────────────┐        HTTPS/JSON        ┌──────────────────────────┐
│   Flutter Frontend   │ ───────────────────────▶ │   Express/TS Backend     │
│  (Android + Web)      │ ◀─────────────────────── │   (JWT auth, REST API)  │
│  Riverpod state        │                          │                          │
│  Dio HTTP client        │                          └──────────┬───────────────┘
│  SQLite offline outbox  │                                     │ Prisma ORM
└─────────────────────┘                                     ▼
                                                    ┌──────────────────┐
                                                    │   PostgreSQL      │
                                                    │  bakery_billing   │
                                                    └──────────────────┘
```

- Stateless backend; JWT carries `sub` (user id), `role`, `bakeryId`.
- Every non-admin route is bakery-scoped: middleware injects `req.user.bakeryId` and
  controllers filter all queries by it — tenants cannot see each other's data.
- Sale creation is the one truly transactional hot path: `prisma.$transaction` validates stock,
  computes totals server-side (ignores client-submitted prices), increments the invoice sequence,
  and performs FEFO batch consumption atomically.
- Frontend follows one consistent service pattern throughout: `Provider<XService>` wrapping a
  shared `Dio` instance, `FutureProvider.autoDispose` (or `.family`) for reads, a shared
  `_guard` → `ApiException` helper for writes, `TabController` + "invalidate stale tab on
  return" pattern across all four dashboards.

## 4. Folder Structure

```
BILLING SYSTEM BAKERY/
├── PROJECT_REBUILD_PLAN.md
├── DEPLOYMENT.md
├── docker-compose.yml
├── backend/
│   ├── package.json / tsconfig.json / .env / .env.example
│   ├── prisma/
│   │   ├── schema.prisma
│   │   └── seed.ts
│   ├── src/
│   │   ├── server.ts / app.ts
│   │   ├── config/ (env.ts, prisma.ts)
│   │   ├── middleware/ (auth.middleware.ts, error.middleware.ts)
│   │   ├── utils/ (asyncHandler.ts, jwt.ts)
│   │   ├── routes/ (auth, admin, owner, customer, category, product, batch,
│   │   │             notification, sale, expense, support, log).routes.ts
│   │   ├── controllers/ (one per route file)
│   │   └── services/ (sale.service.ts, stock.service.ts, log.service.ts, ai.service.ts)
│   └── uploads/products/ (product images — NOT recoverable, empty on rebuild)
├── frontend/
│   ├── pubspec.yaml
│   ├── android/, web/, ios/
│   └── lib/
│       ├── main.dart
│       ├── l10n/ (AppLocalizations + .arb files)
│       ├── core/ (network/api_client.dart, offline/*)
│       ├── models/ (Sale, Product, Customer, BakeryOwner, AppUser, AdminOverview, ...)
│       ├── services/ (auth_controller, product_service, sale_service, admin_service, ...)
│       ├── widgets/ (bounded_content, confirm_dialog, voice_search_button, offline_banner)
│       └── features/
│           ├── auth/screens/login_screen.dart
│           ├── admin/screens/ (admin_dashboard_screen, overview_tab, admin_customers_tab, logs_tab, create_owner_dialog)
│           ├── owner/screens/ (owner_dashboard_screen, analytics_tab, customer_detail_screen)
│           ├── production/screens/ (products_tab, categories_tab, billing_tab, bill_history_tab, batches, label printing)
│           ├── sales_pos/screens/ (new_sale_tab, checkout_sheet, sales_history_tab, receipt_preview_screen)
│           └── settings/screens/ (settings_screen, staff_management, connected_devices, help_support/ai chat)
└── deploy/ (nginx configs, systemd unit files)
```

## 5. Database Schema (verified via live `pg_dump` — ground truth, not reconstructed)

**Enums**
```prisma
enum Role           { ADMIN OWNER SALESPERSON PRODUCTION_STAFF }
enum PaymentMethod  { CASH CARD UPI OTHER UPI_CASH DUE }
enum NotificationType { OUT_OF_STOCK LOW_STOCK EXPIRING_SOON }
```

**Tables** (columns exactly as dumped; all `id` are `text` / cuid-style strings)

- **User**: name, email (unique), phone?, passwordHash, role, isActive, bakeryId? (FK→Bakery,
  SET NULL), createdById? (self-FK, SET NULL), timestamps.
- **Bakery**: name, address?, phone?, email?, logoUrl?, isActive, ownerId (unique FK→User,
  RESTRICT), invoiceSeq (int, default 0 — atomically incremented per sale), timestamps.
- **Category**: bakeryId (FK→Bakery, RESTRICT), name, color?, icon?, createdAt.
  Unique (bakeryId, name).
- **Product**: bakeryId (FK, RESTRICT), categoryId? (FK→Category, SET NULL), name, description?,
  unitPrice (decimal 10,2), unit (default "pcs"), imageUrl?, barcode? (unique), reorderThreshold
  (default 5), currentStock (default 0), isActive, timestamps.
- **StockBatch**: productId (FK→Product, RESTRICT), batchNo, mfgDate, expDate, quantity,
  remainingQty, createdById (FK→User, RESTRICT), createdAt. Indexed on expDate (FEFO ordering).
- **Customer**: bakeryId (FK, RESTRICT), name, phone?, email?, address?, timestamps.
- **Sale**: bakeryId (FK, RESTRICT), salespersonId (FK→User, RESTRICT), customerId? (FK→Customer,
  SET NULL), invoiceNo (unique, format `INV-00001` per bakery), subtotal, discount (default 0),
  tax (default 0), totalAmount, paymentMethod (default CASH), amountPaid (default 0),
  clientRequestId? (unique — idempotency key), createdAt.
- **SaleItem**: saleId (FK→Sale, RESTRICT), productId (FK→Product, RESTRICT), batchId?
  (FK→StockBatch, SET NULL), quantity, unitPrice, subtotal.
- **Expense**: bakeryId (FK, RESTRICT), category, amount, description?, addedById (FK→User,
  RESTRICT), date, createdAt.
- **Notification**: bakeryId (FK, RESTRICT), type, productId? (FK→Product, SET NULL), message,
  isRead (default false), createdAt.
- **ErrorLog**: source, level (default "error"), message, stack?, context? (jsonb), userId?,
  bakeryId?, createdAt. Indexed on createdAt and source.

**Migration history** (already applied to the live DB, in order):
1. `20260713152422_init`
2. `20260713181310_add_bakery_invoice_seq`
3. `20260715065835_add_payment_due_tracking` (added `UPI_CASH`/`DUE` enum values + `Sale.amountPaid`)
4. `20260715121845_add_sale_client_request_id`
5. `20260715154326_add_error_log`

Rebuild approach: write `schema.prisma` to match this exactly, then `npx prisma db pull` to
cross-check against the live DB before generating the client. No destructive migration will be
run — the rebuilt backend reconnects to the existing database as-is.

**Live data currently in the database** (will reappear immediately once reconnected):
- Admin: `admin@bakerybilling.local` (password known: see §11).
- One real bakery, owner "stark", staff "neymar" (salesperson) and "messi" (production staff),
  2 products, 1 category, 1 stock batch. Passwords for stark/neymar/messi are bcrypt hashes —
  **not recoverable**; use the app's own reset-password feature after rebuild.

## 6. Authentication Flow

1. `POST /auth/login` — email+password → bcrypt compare → issues `accessToken` (short-lived) +
   `refreshToken` (long-lived), plus user profile including `bakeryName` (joined from Bakery).
2. Frontend stores tokens in secure storage; Dio interceptor attaches `Authorization: Bearer`,
   and on a 401 transparently refreshes via the refresh token and retries once.
3. `requireAuth` middleware verifies the access JWT and populates `req.user`.
4. `requireRole(...)` middleware gates routes by role; bakery-scoped routes additionally filter
   every query by `req.user.bakeryId` (Admin is the only role allowed to pass an explicit
   `bakeryId` query param to cross tenant boundaries, used by the cross-bakery customer view).
5. Admin account is idempotently seeded from `ADMIN_SEED_NAME/EMAIL/PASSWORD` env vars on
   backend startup (skips if an admin with that email already exists — will not clobber the
   live admin's current password hash).

## 7. Billing Workflow

1. Staff (Owner/Production/Salesperson) opens **New Sale**, searches/scans/taps products into a
   cart (whole-row tap or QR scan), adjusts quantity.
2. **Checkout**: enter/match customer by phone (creates a new Customer if no match), set
   discount/tax, pick payment method (CASH/CARD/UPI/OTHER/UPI_CASH with a cash+UPI split
   amount/DUE for deferred payment), confirm amount paid.
3. Client generates a `clientRequestId` and calls `POST /sales`. If offline, the sale is instead
   written to a local SQLite outbox and shown as "Pending sync".
4. Server, in one transaction: re-validates each item's stock server-side (ignores client
   prices), consumes stock FEFO across `StockBatch` rows (oldest expiry first) and decrements
   `Product.currentStock`, atomically increments `Bakery.invoiceSeq` and formats `INV-#####`,
   inserts `Sale` + `SaleItem` rows. A repeated request with the same `clientRequestId` returns
   the original Sale instead of creating a duplicate (safe retry / offline-sync replay).
5. Client renders a printable PDF receipt and appends the sale to Sales History.
6. Whenever connectivity returns, the sync engine replays any queued offline sales/customers
   through these same endpoints, in order, marking each `synced` or `failed` (e.g. a real stock
   conflict surfaces as "Needs attention" for manual review rather than silently dropping/
   double-decrementing).

## 8. Payment "Integration"

There is no external payment gateway — "payment integration" in this app means **payment method
recording**, not processing:
- `PaymentMethod` enum: CASH, CARD, UPI, OTHER, UPI_CASH (split — separate cash/UPI amount
  fields in the checkout UI, summed into `amountPaid`), DUE (deferred; `amountPaid` can be less
  than `totalAmount`, tracked as an outstanding balance).
- No UPI/card gateway API calls are made; staff manually select how the customer paid.

## 9. Android / Flutter Screens

| Role | Tabs |
|---|---|
| Admin | Overview · Owners · Customers · Logs |
| Owner | Overview · New Sale · Sales · Customers · Products · Categories · Expenses |
| Production Staff | Products · Categories · Billing · Bill History |
| Salesperson | New Sale · Customers · History |

Shared full-screen flows: Login, Checkout sheet (modal), Receipt/Invoice PDF preview & print,
Product detail + Print Label, Customer detail, Settings → Staff Management / Connected Devices
/ Help & Support (AI chat) / Language.

## 10. Backend API Surface

```
/health                                   GET

/auth/login                               POST
/auth/refresh                             POST
/auth/me                                  GET

/admin/overview                           GET   (platform stats)
/admin/owners                             GET POST
/admin/owners/:id                         PATCH DELETE
/admin/owners/:id/active                  PATCH
/admin/owners/:id/password                PATCH
/admin/customers                          GET   (cross-bakery, filter by bakeryId/search)
/admin/customers/export                   GET   (CSV)

/owner/analytics                          GET
/owner/staff                              GET POST
/owner/staff/:id                          PATCH DELETE
/owner/staff/:id/active                   PATCH
/owner/staff/:id/password                 PATCH

/categories                               GET POST
/categories/:id                           PATCH DELETE

/products                                 GET POST (multipart, image upload)
/products/:id                             GET PATCH DELETE
/products/:id/active                      PATCH
/products/:id/adjust-stock                PATCH

/batches?productId=                       GET
/batches                                  POST
/batches/:id                              DELETE

/customers                                GET POST
/customers/:id                            GET PATCH

/sales                                    GET POST   (clientRequestId idempotency)
/sales/:id                                GET

/expenses                                 GET POST DELETE

/notifications                            GET
/notifications/:id/read                   PATCH

/support/chat                             POST  (AI help chatbot)

/logs                                     GET DELETE
/logs/client-error                        POST  (public client-side error reporting)
```

All routes except `/health`, `/auth/login`, `/auth/refresh`, `/logs/client-error` require
`requireAuth`; role/bakery scoping per §6.

## 11. Libraries & Dependencies

**Backend** (`package.json`): `express`, `@prisma/client` + `prisma` (dev), `typescript` + `tsx`
(dev), `zod` (validation), `jsonwebtoken`, `bcrypt`, `multer` (uploads), `cors`, `helmet`,
`morgan`, `dotenv`, `@google/generative-ai` (AI chatbot).

**Frontend** (`pubspec.yaml`): `flutter_riverpod`, `dio`, `flutter_secure_storage`,
`intl` (+ generated `AppLocalizations`), `pdf` + `printing` (receipts/labels), `qr_flutter` +
`mobile_scanner` (QR generate/scan), `speech_to_text` (voice search), `image_picker`,
`sqflite` + `path` (offline outbox/cache), `connectivity_plus`, `uuid`, `share_plus`
(CSV/file export), `cross_file` (transitively, via share_plus).

## 12. Environment Variables

**backend/.env**
```
PORT=4000
DATABASE_URL=postgresql://bakery_user:<any-value>@localhost:5432/bakery_billing?schema=public
JWT_ACCESS_SECRET=<generate new — original not recoverable>
JWT_REFRESH_SECRET=<generate new — original not recoverable>
JWT_ACCESS_EXPIRES_IN=15m
JWT_REFRESH_EXPIRES_IN=30d
ADMIN_SEED_NAME=Main Admin
ADMIN_SEED_EMAIL=admin@bakerybilling.local
ADMIN_SEED_PASSWORD=a+s220+lGAC2y2VN        # known from this conversation; seed is idempotent so existing hash is untouched
UPLOADS_DIR=uploads
GEMINI_API_KEY=<NOT RECOVERABLE — user must supply a new key>
```
> Local Postgres uses `trust` auth (Homebrew default) — any password string in `DATABASE_URL`
> works as long as the host/user/db name are correct, confirmed live.

**frontend**: base API URL is compiled in (`--dart-define` or a constants file) rather than a
`.env` — pointing at `http://localhost:4000` for local dev.

## 13. Future Roadmap (as discussed, not yet built)

- Camera-based weighing-scale integration for auto-detecting weight into a bill — discussed only
  at a conceptual level; recommendation was Bluetooth/USB scale integration over camera OCR
  (OCR misreads would directly corrupt bill amounts). Never scoped or implemented — no code to
  recover, this is genuinely a future idea only.

## 14. Assumptions & Explicit Gaps (please review)

Reconstructed with **high confidence** (verified against live DB or extensively discussed):
database schema, migration history, role/permission model, sale/FEFO transaction logic, API
route list, dashboard tab structure, offline-sync design, payment method set.

**Cannot be recovered — will regenerate or need your input:**
1. `GEMINI_API_KEY` — you'll need to supply a new one for the AI chatbot to work.
2. `JWT_ACCESS_SECRET` / `JWT_REFRESH_SECRET` — will generate fresh random values (this just
   means any previously issued tokens are invalidated; users simply log in again).
3. Passwords for the "stark"/"neymar"/"messi" accounts already in the DB — bcrypt hashes only.
   Use the rebuilt app's own reset-password feature once it's running.
4. Android release signing keystore (`upload-keystore.jks`) and its `key.properties` — binary
   crypto material, not reconstructable. A new debug/release keystore will be generated; if this
   app was ever uploaded to Play Console under the old key, the fingerprint will differ.
5. Uploaded product images (`backend/uploads/products/*`) — the 2 existing Product rows'
   `imageUrl` will point at files that no longer exist; harmless (UI shows a placeholder) until
   re-uploaded.
6. Byte-for-byte original source formatting/comments — reconstructed from conversation memory,
   functionally equivalent but not guaranteed identical to the original files.
7. Exact original nginx/systemd deployment file contents — will rewrite from the documented
   architecture (Docker + nginx reverse proxy + systemd unit), functionally equivalent.

I will call these out again inline if I hit anything else uncertain while rebuilding, rather than
guessing silently.

## 15. Rebuild Order

1. Backend scaffold + schema + auth + middleware (connects to existing DB, admin login works).
2. Backend domain routes/controllers/services (full API surface from §10).
3. Frontend scaffold + core (API client, models, services, auth flow).
4. Frontend dashboards: Admin → Owner → Production → Salesperson.
5. Shared widgets/features: checkout, receipts, labels, offline sync, settings, i18n.
6. Platform config (Android/web) + deployment artifacts.
7. End-to-end verification against the live, already-populated database.

Each milestone will be summarized before moving to the next, per your instructions.
