# YOG MILK — Phase 5.2 Migration Guide (`PHASE_5_2_MIGRATION_GUIDE.md`)
*Safe Forward-Only Deployment Procedure for Development & Staging*
*Date: 1 December 2026*

---

## 1. Prerequisites
Install Docker Desktop, Supabase CLI, and `psql` (per [SQL_COMMANDS_README.md](file:///d:/FreeLancing/YOG milk/YOG_MILK/docs/phase-5/SQL_COMMANDS_README.md)).

## 2. Applying Migrations to a Development Environment
```powershell
# Option A: Clean local Supabase stack (applies 000100–000900 + supabase/seed.sql)
supabase start
supabase db reset

# Option B: Remote Development / Staging project (applies 000100–000900; no dev seed)
supabase login
supabase link --project-ref <your-dev-project-ref>
supabase db push
```

## 3. Verifying Phase 5.2 Corrections
```powershell
psql "$env:DEV_DATABASE_URL" -f supabase/tests/01_database_verification_suite.sql
```
Confirm `NOTICE: PASS [Metadata & Privileges]` and `NOTICE: PASS [Phase 5.2 Suite]` appear with zero errors.

## 4. Production Precautions
- **Do NOT** run `supabase db push` on production until runtime & two-session concurrency tests pass in development/staging.
- **Do NOT** run `supabase/seed.sql` in production.
- Populate `public.business_settings` (`id = 1`) with verified owner legal/FSSAI/contact details before launch.
