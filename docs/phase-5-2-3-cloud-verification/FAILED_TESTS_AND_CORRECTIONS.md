# YOG MILK — Cloud Failed Tests & Corrective Migrations (`FAILED_TESTS_AND_CORRECTIONS.md`)
*Date: 1 December 2026 | Project: `yog-milk-development` (`vnojbpbldezaxiszzgpc`)*

---

## 1. Real Cloud Defects Discovered & Fixed During Phase 5.2.3

### Defect 1: Missing SQL `GRANT` Privileges for `authenticated` & `service_role`
- **Failure Observed:** `ERROR: 42501: permission denied for table retailer_documents` (and `information_schema.role_table_grants` showed `0` table grants for `authenticated` and `service_role` across all 24 `public` tables).
- **Root Cause:** On Supabase Cloud Postgres 17, `supabase db push` creates tables without default `authenticated`/`service_role` grants when explicit `GRANT` statements are absent from migrations.
- **Corrective Migration:** [20261201001200_phase_5_2_3_table_grants.sql](file:///d:/FreeLancing/YOG milk/YOG_MILK/supabase/migrations/20261201001200_phase_5_2_3_table_grants.sql) — applied least-privilege `SELECT`/`INSERT`/`UPDATE`/`DELETE` grants matching `RLS_SECURITY_MATRIX.md` (keeping `orders`, `payments`, `deliveries`, `invoices`, and `audit_logs` `SELECT`-only for `authenticated`), plus `GRANT ALL` for `service_role`.
- **Re-Test Status:** **PASS** (resolved `42501` across all tables).

### Defect 2: `protect_retailer_privileged_columns()` Blocked `place_retailer_order()` Trigger Sync
- **Failure Observed:** `ERROR: P0001: Unauthorized modification of privileged retailer fields.` inside `sync_retailer_pending_payment_block()` when a retailer called `place_retailer_order()`.
- **Root Cause:** `sync_retailer_pending_payment_block()` (`AFTER INSERT ON orders`) updates `retailers.has_pending_payment_block`, which fired `protect_retailer_privileged_columns()` while `current_setting('role', true)` was still `'authenticated'` (retailer session).
- **Corrective Migration:** [20261201001300_phase_5_2_3_trigger_bypass_fix.sql](file:///d:/FreeLancing/YOG milk/YOG_MILK/supabase/migrations/20261201001300_phase_5_2_3_trigger_bypass_fix.sql) — allows ONLY nested trigger depth `pg_trigger_depth() >= 2` with transaction-local `yogmilk.internal_pending_block_sync = 'on'` to update `has_pending_payment_block` while keeping direct client updates (`pg_trigger_depth() = 1`) and all other privileged columns blocked.
- **Re-Test Status:** **PASS** (`01_database_verification_suite.sql` exited `0`).
