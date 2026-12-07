# Deployment guide: Hetzner + GitHub Actions + Supabase

## How it fits together

```
 feature branch ──PR──▶ dev ──PR──▶ main
                                      │
                                GitHub Actions
                                      │
   lint+typecheck+tests → build Docker image → push to GHCR
                     → run Drizzle migrations on Supabase (prod project)
                     → SSH to server → pull image → restart app + worker
                     → smoke test: GET <APP_URL>/api/health must return 200
                                      │
                                      ▼
   Hetzner VPS:  shared Caddy (HTTPS, /opt/proxy) ── <domain> → app-production    worker-production
```

- Only `main` deploys. `dev` is the integration branch and is not deployed anywhere. (Up to v1.0.0 there was a second environment, `development`, on `dev.<domain>`.)
- **app-production** is the Next.js web app. **worker-production** runs from the same image (`bun worker.js`) and does the scheduled jobs, e.g. fetching measurements. There is exactly one worker.
- Health endpoints: `/api/health/live` only checks that the process is up (Docker uses it). `/api/health` checks the DB and the age of the last successful sync and returns **503** when something is wrong. Point your uptime monitor at it.

- **Supabase** hosts the database. The server only runs the app.
- **GHCR** (GitHub Container Registry) stores the Docker images. It's free and private by default.
- **Caddy** is the web server in front of the app. It gets HTTPS certificates automatically. It is **shared by every project on the server**: it lives in `/opt/proxy` (files in `deploy/proxy/`), and each project's deploy drops a site file into `/opt/proxy/sites/<project>.caddy`. Apps reach Caddy over the Docker network `web` under a unique alias (WindIQ: `windiq-app`).
- No domain yet? The setup uses `<ip>.sslip.io`. It's a free hostname that resolves to your IP and still gets real HTTPS.

Steps 1–5 are one-time setup. After that you only push code.

---

## 1. Collect your Supabase values

In the Supabase dashboard of the project:

| What | Where | Used as |
| --- | --- | --- |
| **Transaction pooler** URI (port **6543**) | Connect → ORMs / Connection string → Transaction pooler | `DATABASE_URL` (the running app) |
| **Session pooler** URI (port **5432**) | Connect → Connection string → Session pooler | `MIGRATION_DATABASE_URL` (CI migrations) |

Notes:
- Replace `[YOUR-PASSWORD]` with the database password. If the password contains special characters (`@ : / ? #`), URL-encode them or reset the password to an alphanumeric one.
- Don't use the "Direct connection" (`db.<ref>.supabase.co`). It's IPv6-only, and GitHub runners have no IPv6.
- Recommended: Project Settings → **Data API** → disable it. The app only talks to Postgres via Drizzle, so the public REST API isn't needed. (All tables have RLS enabled anyway, which blocks it as a second line of defense.)

For local development, put the values into `.env.local` (see `.env.example`).

## 2. Create SSH keys (on your machine)

```bash
# Your personal key for logging into the server (skip if ~/.ssh/id_ed25519 exists)
ssh-keygen -t ed25519 -C "you@laptop"

# A separate key that ONLY GitHub Actions uses (no passphrase)
ssh-keygen -t ed25519 -f ~/.ssh/windiq_deploy -N "" -C "github-actions-deploy"
```

## 3. Create the Hetzner server

1. Sign up at https://console.hetzner.cloud, then create a project (e.g. "WindIQ").
2. **Add Server**:
   - Location: Falkenstein / Nuremberg (Germany) or Helsinki
   - Image: **Ubuntu 24.04**
   - Type: the cheapest **shared x86 (Intel/AMD)** plan with ≥ 4 GB RAM. Avoid the **ARM (Ampere)** plans: the CI builds x86 (amd64) images, which won't run on ARM.
   - Networking: keep Public IPv4 enabled
   - SSH keys: **Add SSH key** → paste `~/.ssh/id_ed25519.pub` (your personal key)
   - Create. Note the IPv4 address.
3. Copy the `deploy/` folder to the server and run the setup script:

```bash
scp -r deploy root@<SERVER_IP>:
ssh root@<SERVER_IP> bash deploy/setup-server.sh
```

When prompted:
- **GitHub repo**: `<your-github-user>/WindIQ-Case-Study`
- **Domain**: press Enter to use sslip.io for now
- **Deploy public key**: paste the output of `cat ~/.ssh/windiq_deploy.pub`

The script installs Docker, a firewall (only ports 22/80/443), fail2ban and automatic security updates. It disables SSH password login, creates a `deploy` user for GitHub Actions and prepares the shared Caddy in `/opt/proxy` (`deploy/setup-proxy.sh`). At the end it prints the URL and a **host-key line**; keep both for step 4.

Check that the deploy key works: `ssh -i ~/.ssh/windiq_deploy deploy@<SERVER_IP> docker ps`

**Server set up before v1.0.1** (Caddy still inside the WindIQ stack): run the proxy setup once, then deploy as usual. The deploy removes the old Caddy and dev containers, copies the old certificates into the shared proxy and starts it.

```bash
scp -r deploy root@<SERVER_IP>:
ssh root@<SERVER_IP> bash deploy/setup-proxy.sh
```

## 4. Create the GitHub repo and configure it

Create the repo as **public**. On GitHub Free, environment secrets/variables and deployment branch rules only work in public repos (private repos need GitHub Pro/Team). No secrets live in the repo: `.env*`, the case study PDF and the research notes are gitignored. Double-check with `git status` before every first push.

```bash
git add -A && git commit -m "Initial setup"
git branch -M main
git remote add origin git@github.com:<you>/WindIQ-Case-Study.git
git push -u origin main          # → first deploy (will fail until secrets exist; that's OK)
git switch -c dev && git push -u origin dev
```

On GitHub, open **Settings**:

### 4a. Repository secrets (Settings → Secrets and variables → Actions → *Secrets* → New repository secret)

| Name | Value |
| --- | --- |
| `SSH_HOST` | the server IP |
| `SSH_PRIVATE_KEY` | full contents of `~/.ssh/windiq_deploy` (the file **without** `.pub`) |
| `SSH_KNOWN_HOSTS` | the host-key line printed by the setup script (`<ip> ssh-ed25519 AAAA…`) |
| `WINDIQ_CLIENT_ID` | from the case study PDF |
| `WINDIQ_CLIENT_SECRET` | from the case study PDF |

### 4b. Environment (Settings → Environments → New environment)

Create **`production`**:

- **Deployment branches and tags** → "Selected branches": `main`.
- (optional) **Required reviewers**: add yourself so deploys wait for a click.
- **Environment secrets**:
  - `DATABASE_URL`: transaction pooler URI (6543)
  - `MIGRATION_DATABASE_URL`: session pooler URI (5432)
- **Environment variables**:
  - `APP_URL`: e.g. `https://<ip>.sslip.io`, without a trailing slash. The deploy turns its host into the Caddy site, the smoke test calls it, and it's shown as a link on the deploy run.

### 4c. Protect `main` (Settings → Rules → Rulesets → New branch ruleset)

Target `main` (and optionally `dev`): require a pull request, and require the **CI / check** status check to pass.

## 5. First deploy

Actions tab → **Deploy** → *Run workflow* on `main`. Then open the URL.
If something fails, click into the failed step; the log tells you which secret or variable is wrong.

---

## Day-to-day workflow

The branch model lives in `docs/WORKFLOW.md`. For deployment it means:

1. A PR into `dev` or `main` runs CI: lint, typecheck, tests and build, and fails if you forgot to generate a migration.
2. Merging into `dev` deploys nothing.
3. Merging into `main` migrates the database and deploys.

### Migration rules of thumb

- Migrations run **before** the new container starts, so the old code briefly runs against the new schema. Make changes **backwards compatible**:
  - Adding tables/nullable columns: fine.
  - Renaming or dropping a column: do it in two releases (1. add the new column and update the code; 2. drop the old one).
- Drizzle has no automatic "down" migrations. To undo something, write a new migration.
- Keep RLS enabled on every `public` table (see the comment in `schema.ts`).

### Useful server commands

```bash
ssh root@<SERVER_IP>
cd /opt/windiq
docker compose ps                         # what's running
docker compose logs -f app-production     # app logs (Ctrl+C to exit)
docker compose logs -f worker-production  # worker logs (JSON lines)
docker compose restart app-production

cd /opt/proxy                             # the shared Caddy
ls sites/                                 # one site file per project
docker compose logs -f caddy              # HTTPS / proxy logs
```

### Rolling back the app

Every deploy also pushes an image tagged `production-<commit-sha>`. The simplest rollback is to revert the commit on `main` and let the pipeline run. For an emergency rollback on the server:

```bash
cd /opt/windiq && source .env
docker login ghcr.io -u <github-user>     # password: a GitHub token with read:packages
docker pull $IMAGE_REPO:production-<old-sha>
docker tag  $IMAGE_REPO:production-<old-sha> $IMAGE_REPO:production
docker compose up -d app-production worker-production
```

### Switching to a real domain later

1. At your DNS provider, create an **A record** pointing `example.com` to the server IP.
2. Set `APP_URL` in the GitHub `production` environment to `https://example.com`.
3. Run the **Deploy** workflow. It rewrites `/opt/proxy/sites/windiq.caddy` and reloads Caddy.
