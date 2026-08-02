# VPS deployment runbook — bakeryapi.dofida.in

Target host: `srv1782496`. This deploy is designed to sit **alongside** the
existing Plantbill stack without touching it:

| Resource | Already in use (do not touch) | This project uses |
| --- | --- | --- |
| App port | 8000 (uvicorn/plantbill), 8001 (docker-proxy) | **4100**, bound to `127.0.0.1` only |
| Postgres | cluster `16/main` on `127.0.0.1:5432`, DB(s) for plantbill | **same cluster**, new role `bakery_user` + new DB `bakery_billing` |
| nginx | `admin.bmwholistics.in.conf`, `api.bmwholistics.in.conf`, `plantbill`, `tuff` | **new** file `bakeryapi.dofida.in.conf` |
| systemd | `plantbill-backend.service` | **new** `bakery-backend.service` |

Nothing below restarts postgres or the plantbill service. nginx is only ever
`reload`ed (graceful, existing connections survive) — never restarted.

---

## 0. Prerequisite: DNS

Before starting, add an **A record** for `bakeryapi.dofida.in` pointing at the
VPS's public IP, and wait for it to resolve. Certbot in step 7 fails without it.

```bash
dig +short bakeryapi.dofida.in    # must print your VPS IP
```

## 1. Install Node 22 (skip if already present)

```bash
node -v    # if this prints v22.x, skip this step
curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
sudo apt-get install -y nodejs
node -v && npm -v
```

## 2. Create the service user and app directory

```bash
sudo useradd --system --create-home --home-dir /var/www/bakery-billing --shell /usr/sbin/nologin bakery
```

`useradd --create-home` already creates `/var/www/bakery-billing` owned by
`bakery`, so no extra `mkdir`/`chown` is needed.

**Check first that no nginx site serves `/var/www` itself.** Living under the
web root means that if some server block has `root /var/www;`, the whole
source tree — including `.env` with the DB password and JWT secrets — becomes
downloadable over HTTP. (`/opt` has no such exposure; this is the one cost of
putting it here.)

```bash
grep -rn "root /var/www;\|root /var/www/;" /etc/nginx/sites-enabled/ /etc/nginx/nginx.conf
```

If that prints nothing, you're fine. If it prints a match, add a deny rule to
that server block before continuing:

```nginx
location ^~ /bakery-billing/ { deny all; return 404; }
```

Either way, verify after step 7 that the tree is not reachable — both of these
must return 404 or connection-refused, never file contents:

```bash
curl -sI http://bakeryapi.dofida.in/bakery-billing/backend/.env
curl -sI https://<your-other-sites>/bakery-billing/backend/.env
```

## 3. Clone the repo

```bash
sudo -H -u bakery git clone https://github.com/Ahd4wnn/bakery-bill.git /var/www/bakery-billing/src
sudo ln -sfn /var/www/bakery-billing/src/backend /var/www/bakery-billing/backend
```

The symlink keeps the systemd unit's `WorkingDirectory` stable across
re-clones.

## 4. Create the database and write .env — one block, no manual editing

Additive only: a new role and DB inside the **existing** cluster. Nothing
alters an existing role, database, or `postgresql.conf`.

Run this as a single paste so the generated password carries from the
`CREATE ROLE` into the `.env` — if you split it across sessions the shell
variable is lost and the two will not match.

```bash
# Hex, not base64: +, / and = are reserved characters in a DATABASE_URL URI
# and would corrupt the connection string.
DB_PASS=$(openssl rand -hex 24)
JWT_A=$(openssl rand -hex 32)
JWT_R=$(openssl rand -hex 32)
ADMIN_PASS=$(openssl rand -hex 12)

sudo -u postgres psql -c "CREATE ROLE bakery_user LOGIN PASSWORD '$DB_PASS';"
sudo -u postgres psql -c "CREATE DATABASE bakery_billing OWNER bakery_user;"

sudo tee /var/www/bakery-billing/backend/.env >/dev/null <<EOF
PORT=4100
HOST=127.0.0.1
DATABASE_URL="postgresql://bakery_user:${DB_PASS}@127.0.0.1:5432/bakery_billing?schema=public"
JWT_ACCESS_SECRET="${JWT_A}"
JWT_REFRESH_SECRET="${JWT_R}"
JWT_ACCESS_EXPIRES_IN=15m
JWT_REFRESH_EXPIRES_IN=30d
ADMIN_SEED_NAME="Main Admin"
ADMIN_SEED_EMAIL="admin@bakery.in"
ADMIN_SEED_PASSWORD="${ADMIN_PASS}"
UPLOADS_DIR=/var/www/bakery-billing/backend/uploads
EOF

sudo chown bakery:bakery /var/www/bakery-billing/backend/.env
sudo chmod 600 /var/www/bakery-billing/backend/.env

echo "=========================================="
echo "  SAVE THIS — admin login for the app:"
echo "  email:    admin@bakery.in"
echo "  password: $ADMIN_PASS"
echo "=========================================="

# Confirm the existing databases are all still there and untouched:
sudo -u postgres psql -c "\l"
```

Note the heredoc terminator is unquoted (`<<EOF`, not `<<'EOF'`) — that's
deliberate, it's what lets the shell expand the generated secrets. The
password is written straight to a 600-root-then-bakery-owned file and never
goes through your clipboard.

`GEMINI_API_KEY` (in-app AI help chat) and `GOOGLE_CLIENT_ID` ("Continue with
Google") are optional — leave them out and those two features return a clear
"not configured" error while everything else works.

## 6. Build and start the backend

```bash
# -H sets HOME to /var/www/bakery-billing; without it npm tries to write its
# cache to /root/.npm and fails on permissions.
cd /var/www/bakery-billing/backend
sudo -u bakery mkdir -p uploads/products
sudo -H -u bakery npm ci
sudo -H -u bakery npx prisma generate
sudo -H -u bakery npx prisma migrate deploy   # creates the schema in bakery_billing only
sudo -H -u bakery npm run build

sudo cp /var/www/bakery-billing/src/deploy/bakery-backend.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now bakery-backend
sudo systemctl status bakery-backend --no-pager

# Should print {"status":"ok","db":"connected",...}
curl -s http://127.0.0.1:4100/health

# Confirm we are on 4100/localhost only and nothing else moved:
sudo ss -tlnp | grep -E ':(80|443|4100|8000|8001|5432) '
```

The last command should show 8000, 8001, 5432 exactly as before, plus a new
`127.0.0.1:4100` line. Port 4100 must **not** appear as `0.0.0.0:4100`.

## 7. nginx + HTTPS

```bash
sudo cp /var/www/bakery-billing/src/deploy/nginx-backend.conf \
        /etc/nginx/sites-available/bakeryapi.dofida.in.conf
sudo ln -s /etc/nginx/sites-available/bakeryapi.dofida.in.conf /etc/nginx/sites-enabled/

sudo nginx -t          # MUST say "syntax is ok / test is successful" before reloading
sudo systemctl reload nginx     # reload, NOT restart — existing sites keep serving

sudo certbot --nginx -d bakeryapi.dofida.in      # only touches this one server block

curl -s https://bakeryapi.dofida.in/health
```

If `nginx -t` fails, **do not reload** — fix the file first; the running config
stays live and the other sites are unaffected.

Do **not** open port 4100 in the firewall. The API is reached only through
nginx on 443.

## 8. Log in

The admin account is seeded on first boot from `ADMIN_SEED_EMAIL` /
`ADMIN_SEED_PASSWORD`. The seed is idempotent and never overwrites an existing
admin. Log into the APK with those credentials, or self-register a bakery
owner from the app's register screen (30-day trial).

---

## Updating after a code change

```bash
cd /var/www/bakery-billing/src && sudo -H -u bakery git pull
cd backend
sudo -H -u bakery npm ci
sudo -H -u bakery npx prisma migrate deploy
sudo -H -u bakery npm run build
sudo systemctl restart bakery-backend
```

## Web app — bakery.dofida.in

The Flutter web build is served as static files by nginx. It is built on the
dev machine (the VPS has no Flutter SDK) and the output is uploaded.

The document root is `/var/www/bakery-web`, deliberately **not** a directory
inside the repo checkout: the checkout also contains `backend/.env`, and an
nginx `root` at any ancestor of that file would publish your database password
and JWT secrets.

```bash
# On the VPS, once:
sudo mkdir -p /var/www/bakery-web
sudo chown -R $USER:$USER /var/www/bakery-web
```

Upload `frontend/build/web/` from the dev machine into `/var/www/bakery-web/`,
then:

```bash
sudo cp /var/www/bakery-billing/src/deploy/nginx-frontend.conf \
        /etc/nginx/sites-available/bakery-web
sudo ln -sf /etc/nginx/sites-available/bakery-web /etc/nginx/sites-enabled/bakery-web
sudo nginx -t && sudo systemctl reload nginx     # reload, never restart
sudo certbot --nginx -d bakery.dofida.in
```

The browser enforces CORS, so the API must name this origin explicitly —
without it every request from the web app fails at the preflight:

```bash
echo 'CORS_ORIGINS="https://bakery.dofida.in"' | sudo tee -a /var/www/bakery-billing/backend/.env
sudo systemctl restart bakery-backend
```

## Logs / troubleshooting

```bash
sudo journalctl -u bakery-backend -f          # app logs
sudo journalctl -u bakery-backend -n 100 --no-pager
sudo tail -f /var/log/nginx/error.log
```

## Backups (set this up before real data goes in)

```bash
sudo -u postgres pg_dump bakery_billing | gzip > /var/backups/bakery_$(date +%F).sql.gz
```

Add to root's crontab for a nightly dump plus the uploads dir:

```
0 2 * * * sudo -u postgres pg_dump bakery_billing | gzip > /var/backups/bakery_$(date +\%F).sql.gz
15 2 * * * tar czf /var/backups/bakery_uploads_$(date +\%F).tar.gz /var/www/bakery-billing/backend/uploads
```

## Rollback / full removal

Removing this deploy leaves the plantbill stack completely intact:

```bash
sudo systemctl disable --now bakery-backend
sudo rm /etc/systemd/system/bakery-backend.service && sudo systemctl daemon-reload
sudo rm /etc/nginx/sites-enabled/bakeryapi.dofida.in.conf
sudo nginx -t && sudo systemctl reload nginx
sudo -u postgres psql -c "DROP DATABASE bakery_billing;"
sudo -u postgres psql -c "DROP ROLE bakery_user;"
sudo rm -rf /var/www/bakery-billing
```
