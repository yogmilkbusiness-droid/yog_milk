# YOG MILK — Phase 5.2.2 Migration Guide (`PHASE_5_2_2_MIGRATION_GUIDE.md`)
*Safe Forward-Only Deployment Procedure (Development & Staging Only)*
*Date: 1 December 2026*

---

## 1. Applying Migrations & Verifying in Development
```powershell
# Local stack (requires Docker + Supabase CLI)
supabase start
supabase db reset

# Remote Development / Staging (migrations only; never run seed.sql in production)
supabase login
supabase link --project-ref <your-dev-project-ref>
supabase db push

# Run full rolled-back verification suite
psql "$env:DEV_DATABASE_URL" -f supabase/tests/01_database_verification_suite.sql
```
> **Note:** Migration `20261201001100` includes an automatic preflight check that halts safely if duplicate `provider_payment_id` or `provider_order_id` records already exist.
