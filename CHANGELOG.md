# Changelog

All versions of the WindIQ case study (Vidia Equity). Newest first. Process: [docs/WORKFLOW.md](docs/WORKFLOW.md).

## v1.0.1 – 2026-12-06

- Caddy moved out of the WindIQ stack into a shared proxy in `/opt/proxy`, so other projects can use the same server
- Dev environment dropped: only production is deployed, from `main`
- Deploy checks `APP_URL`, keeps the old Caddy until the app is healthy, carries certificates over and restores the site file if a reload fails
- `/ship` skill renamed to `/ship-pr`

## v1.0.0 – 2026-11-19

First release: the live yield dashboard goes to production.

- beta.1: workflow rules, /ship, /release and commit skills, German project guide, CHANGELOG (#1)
- beta.2: PRs merged on "merge #N" with the exact squash message; forward integration as a merge commit (#2)
- beta.3: architecture doc, ESLint layer boundaries, data access layer, Prettier (#3)
- beta.4: wind readings validated test-first, WindIQ source adapter, measurements storage, full-year import, coverage on the start page (#4)
- beta.5: yield calculation (height correction, power curve, gross/net AEP, P50, P90) with turbine and site versions per result (#5)
- beta.6: corrections fetched via `updated_since` from a per-mast cursor (#6)
- beta.7: timeouts, retries with backoff, token renewal on 401, response shape checks, outage notice (#7)
- beta.8: dashboard with navy rail, key figures and the derivation from wind to P90 (#8)
- beta.9: P50/P90 trend, energy per month, rejected readings and worker runs (#9)
- beta.10: docs name Vidia Equity as the company; "Annahmen" section; shared coverage colors (#10)
- beta.11: trend chart shows dots for the hovered or tapped result (#11)
- beta.12: dashboard refreshes itself via /api/version, live pill and difference chip (#12)
- `package.json` version now carries the `v` prefix (`v1.0.0`)

## v1.0.0-beta.12 – 2026-11-19

- Dashboard refreshes itself when the worker stores something new, without a reload
- /api/version returns a data version; the page polls it every 30 s and on tab focus
- Rail pill reads "Live · vor 12 s" with a pulsing dot while data is fresh
- Pill reads "Daten veraltet" or "Keine Verbindung" with a still dot when it cannot vouch for live data
- P90/P50 show a short difference chip when a refresh changes them

## v1.0.0-beta.11 – 2026-11-19

- Trend chart shows P50/P90 dots only for the hovered or tapped result
- Trend subtitle counts results and points to hover or tap for details

## v1.0.0-beta.10 – 2026-11-18

- Docs name Vidia Equity as the company and WindIQ as the project
- README section "Offene Fragen an WindIQ" becomes "Annahmen"; the points asked by email are marked
- Correct the note on negative wind speeds: small but nonzero effect through extrapolation
- Data coverage on the navy rail uses the same status colors as the monthly strip

## v1.0.0-beta.9 – 2026-11-18

- Dashboard shows the trend of P50 and P90, energy per month with each month's data coverage, rejected readings per reason and the latest worker runs with a link to the status page
- Each result stores its months and rejections (migration 0005); months are scaled up to their full hours and add up to gross AEP (test-first in core)
- Chart tooltips open instantly on hover and on tap
- The public page shows no raw error text; a run left open past the sync limit shows as aborted

## v1.0.0-beta.8 – 2026-11-18

- Dashboard in WindIQ's style: navy rail with site, data status, app version, P90 (bank) and P50 (project developers), data coverage with the 70 % / 90 % thresholds
- Key figures: gross and net AEP, full-load hours, capacity factor
- Derivation for consultants: mean wind at mast → height factor → hub, then a waterfall from gross over each loss to net and P90, each step with its turbine or site version
- Each result now stores the mean wind at the mast (migration 0004); `deriveYield` in core re-traces the stored result, tested against the reference values

## v1.0.0-beta.7 – 2026-11-18

- Every WindIQ request has a 30 s timeout; 5xx, 429, network errors and timeouts are retried up to 4 times with growing waits, honouring `Retry-After`
- An expired token (401) is renewed once and the request repeated
- Measurement pages and the token response are shape-checked; a reading without a valid hour or version is skipped and logged instead of failing the page
- Worker logs every retry and skipped reading
- Start page shows an outage notice once the last successful sync is older than 2 h; the last result stays visible

## v1.0.0-beta.6 – 2026-11-18

- Worker fetches corrections via `updated_since` from its own per-mast cursor, saved after every page
- A reading replaces the stored one only with a higher version (test-first in core)
- `sync_runs` counts corrections per run, also for failed runs
- New hours are fetched before corrections, so a correction problem cannot hold them back
- Recalculation check moved into core and tested: corrections and new turbine or site versions create a new result

## v1.0.0-beta.5 – 2026-11-18

- Yield calculated test-first: height correction, power curve, gross and net AEP, P50, P90, extrapolated to a full year, with coverage warnings below 90 % and 70 %
- Turbine and site fetched from the API, shape-checked and stored once per version
- Worker recalculates after every sync and stores a result with its window and versions whenever an input changed
- Start page shows P50, P90 and data coverage from the latest result; `/api/health` also watches the yield job
- Applying database migrations now needs the user's go

## v1.0.0-beta.4 – 2026-11-17

- Wind readings are checked test-first: UTC hour, m/s value and a status per reading (`missing`, `sentinel`, `out_of_range`, …)
- Worker imports the full year from the WindIQ API, then syncs new hours every 15 minutes; 5xx answers are retried
- Readings stored per mast and hour with raw value and version; newest version wins
- Start page shows the data coverage of the last 12 months
- `/ship` and `/release` wait for CI checks to appear

## v1.0.0-beta.3 – 2026-11-17

- Architecture with fixed layers in `docs/ARCHITECTURE.md`, enforced by ESLint
- `sync_runs` access moved into a db repository; data access layer `src/server` for the web app
- Prettier with Tailwind class sorting and `noUncheckedIndexedAccess`, both checked in CI
- `/ship` reviews every branch with `code-review` and `simplify` before the PR

## v1.0.0-beta.2 – 2026-11-17

- PRs are merged by Claude on the user's "merge #N", with the exact squash commit message
- Forward integration lands as a real merge commit
- GitHub deletes merged branches automatically

## v1.0.0-beta.1 – 2026-11-17

- Workflow rules for branches, merges and versioning (`docs/WORKFLOW.md`)
- Project skills `/ship`, `/release` and `commit`; UI PRs carry screenshots
- This changelog, starting with the 0.1.0 foundation
- German README as the project guide, mirrored in Linear
- Branch protection for `dev`, ESLint ignores the worker bundle

## 0.1.0 – 2026-11-16

- Next.js 16 app with React 19, shadcn/ui, Tailwind 4 and bun
- Drizzle schema and migrations on Supabase Postgres, with a `sync_runs` table
- Background worker with a sync loop, JSON logs and a heartbeat for Docker
- Health checks `/api/health/live` and `/api/health`
- Docker image, Hetzner server with Caddy, GitHub Actions for CI and deploy
