# YOG MILK — Phase 5.2.1 Migration Guide (`PHASE_5_2_1_MIGRATION_GUIDE.md`)
*Safe Forward-Only Deployment Guide (Development & Staging)*
*Date: 1 December 2026*

---

## 1. Pre-Migration Data Check (If Applying to an Existing Dev DB)
Before applying `20261201001000_phase_5_2_1_corrective_hardening.sql` to an already-seeded dev database, check for any duplicate `provider_order_id` or `provider_payment_id` rows:
```sql
SELECT provider_order_id, COUNT(*) FROM public.payments WHERE provider_order_id IS NOT NULL GROUP BY 1 HAVING COUNT(*) > 1;
SELECT provider_payment_id, COUNT(*) FROM public.payment_transactions WHERE provider_payment_id IS NOT NULL GROUP BY 1 HAVING COUNT(*) > 1;
```

## 2. Apply Migrations & Run Verification
```powershell
# Local stack (requires Docker + Supabase CLI)
supabase start
supabase db reset

# Remote Development / Staging (migrations only; never run seed.sql in production)
supabase login
supabase link --project-ref <your-dev-project-ref>
supabase db push

# Verify
psql "$env:DEV_DATABASE_URL" -f supabase/tests/01_database_verification_suite.sql
```
