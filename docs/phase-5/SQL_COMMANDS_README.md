# YOG MILK — SQL Commands & Supabase Execution Guide (`SQL_COMMANDS_README.md`)
*Complete Setup, Migration, Seeding, Verification & Recovery Guide (Phase 5.1)*
*Date: 1 December 2026*

---

## 1. Prerequisites & Missing Local Tools Setup

Local check on 2026-12-01 confirmed `supabase`, `psql`, and `docker` are **not installed** on this Windows host.

1. **Docker Desktop** (for local `supabase start`): https://docs.docker.com/desktop/install/windows-install/
2. **Supabase CLI** (via Scoop):
   ```powershell
   scoop bucket add supabase https://github.com/supabase/scoop-bucket.git
   scoop install supabase
   ```
3. **PostgreSQL CLI (`psql`)** (for verification & two-session concurrency tests): `scoop install postgresql`
4. **Environment Variables** (NEVER expose `SUPABASE_SERVICE_ROLE_KEY` in Flutter or browser code):
   ```env
   NEXT_PUBLIC_SUPABASE_URL=https://<project-ref>.supabase.co
   NEXT_PUBLIC_SUPABASE_ANON_KEY=<anon-key>
   SUPABASE_SERVICE_ROLE_KEY=<service-role-key-server-only>
   ```

---

## 2. Migration Order & Deployment (`000100`–`000800`)

Migrations in `supabase/migrations/` (including `20261201000800_phase_5_1_hardening.sql`) contain **zero fake development data**:

```powershell
# Local clean database + dev seed.sql (requires Docker + Supabase CLI)
supabase start
supabase db reset

# Remote Development / Staging / Production push (migrations only; requires backup & approval for prod)
supabase login
supabase link --project-ref <project-ref>
supabase db push
```
> *Status: Commands above are NOT EXECUTED locally due to missing CLI/Docker.*

---

## 3. Development Seed & Verification Commands

```powershell
# Load dev seed manually into a remote DEV/STAGING DB (NEVER production):
psql "$env:DEV_DATABASE_URL" -f supabase/seed.sql

# Run deterministic rolled-back verification suite:
psql "$env:DEV_DATABASE_URL" -f supabase/tests/01_database_verification_suite.sql

# Run dual-session concurrency tests per:
# supabase/tests/02_concurrency_two_session_tests.md
```

---

## 4. Pre-Launch `business_settings` Configuration

Before production go-live, replace `PENDING_CONFIGURATION` placeholders in `public.business_settings` (`id = 1`) with verified legal entity name, FSSAI number, hub address, phone, and support email via the Admin `/settings` desk or `SUPER_ADMIN` SQL update.

---

## 5. Recovery & Production Precautions
- Enable Supabase PITR / `pg_dump` backup before every production migration.
- Never rewrite migrations already applied to production; use forward-only migrations.
- Never run `supabase/seed.sql` in production.
- Never commit `.env` or embed `SUPABASE_SERVICE_ROLE_KEY` in Flutter/Next.js client bundles.
