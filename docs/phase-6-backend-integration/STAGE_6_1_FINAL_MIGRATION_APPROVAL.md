# YOG MILK — Stage 6.1 Final Migration Approval Gate (`STAGE_6_1_FINAL_MIGRATION_APPROVAL.md`)
*Date: 1 December 2026 | Target Project: `yog-milk-development` (`vnojbpbldezaxiszzgpc`)*

---

## 1. Exact Inspected Live Function Definitions

### 1.1 `public.is_service_role_context()` (Live DB Inspection)
- **Owner:** `postgres` | **Security:** `STABLE SECURITY DEFINER` | **Search Path:** `""`
- **Live Definition:**
```sql
CREATE OR REPLACE FUNCTION public.is_service_role_context()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT pg_catalog.current_setting('role', true) = 'service_role'
      OR COALESCE((pg_catalog.current_setting('request.jwt.claims', true)::jsonb ->> 'role'), '') = 'service_role';
$function$
```
- **Why `authenticated` Users Cannot Spoof It:** On every Supabase API request, PostgREST sets `role = 'authenticated'` (or `'anon'`) and populates `request.jwt.claims` exclusively from the **cryptographically verified JWT**; browser clients cannot `SET` `request.jwt.claims` or `role`.
- **Why DB Maintenance Is Not Misclassified:** Direct SQL Editor / migration sessions run as `postgres` (or `supabase_admin`) with `request.jwt.claims` unset, so both clauses evaluate to `FALSE`.

### 1.2 `public.write_audit_log(...)` (Live DB Inspection)
- **Owner:** `postgres` | **Security:** `SECURITY DEFINER` | **Search Path:** `""`
- **Signature:** `(p_actor_id uuid, p_actor_name text, p_actor_role text, p_action_type text, p_action_label text, p_target_type text, p_target_id text, p_before jsonb, p_after jsonb, p_reason text DEFAULT NULL::text) RETURNS void`
- **Excerpt:** Acquires `pg_catalog.pg_advisory_xact_lock(90421001)`, reads latest `tamper_seal_hash`, generates `nextval` on `seq_num`, serializes `COALESCE(p_actor_id::TEXT, '')` into canonical JSON, computes `public.sha256_hex(v_payload)`, and inserts into `public.audit_logs`.

---

## 2. Live Privilege Verification (Verified on `vnojbpbldezaxiszzgpc`)

| Object | `public` | `anon` | `authenticated` | `service_role` |
|---|---|---|---|---|
| `public.is_service_role_context()` (`EXECUTE`) | `false` | `false` | `false` | `false` |
| `public.write_audit_log(...)` (`EXECUTE`) | `false` | `false` | `false` | `false` |
| `public.business_settings` (`SELECT`) | `false` | `false` | `true` | `true` |
| `public.business_settings` (`UPDATE`) | `false` | `false` | `true` | `true` |
| `public.business_settings` (`INSERT` / `DELETE`) | `false` | `false` | `false` | `true` |

---

## 3. Actor Attribution Security Analysis (Cases A, B, C)
- **Case A (`auth.uid() IS NOT NULL` — Authenticated User):** `set_business_settings_updated_by()` unconditionally overwrites `NEW.updated_by := auth.uid()`, preventing browser spoofing. `audit_business_settings_update()` queries `profiles.full_name` and `user_roles.role` (`user_roles.user_id` is `UNIQUE`, filtered by `is_active = TRUE`), preventing inactive-admin attribution.
- **Case B (`is_service_role_context()` — Trusted `service_role`):** Only accepts `NEW.updated_by` when it differs from `OLD.updated_by` AND exists in `public.user_roles WHERE is_active = TRUE`; otherwise resets `NEW.updated_by := NULL` and logs `'Supabase Service Role'` / `'SERVICE_ROLE'`. Prevents inheriting `OLD.updated_by`.
- **Case C (Direct DB Maintenance / Migration):** Resets `NEW.updated_by := NULL` and logs `actor_user_id = NULL`, `'Database Maintenance'`, `'SYSTEM'`.
- **No-Op Guard & Trigger Ordering:** `trg_business_settings_set_updated_by` (`BEFORE UPDATE`) runs alphabetically before `trg_business_settings_updated_at` (`set_updated_at()`), both before `trg_business_settings_audit` (`AFTER UPDATE`). `audit_business_settings_update()` compares `to_jsonb(OLD) - 'updated_at' - 'updated_by'` vs `to_jsonb(NEW) - 'updated_at' - 'updated_by'`, skipping no-op updates.

---

## 4. Audit-Log Compatibility Analysis
- `public.audit_logs.actor_user_id` is verified `uuid, is_nullable = YES` (FK to `profiles(id)`), `actor_name` and `actor_role` are `NOT NULL`.
- Therefore, `SYSTEM` and `SERVICE_ROLE` entries with `p_actor_id = NULL` insert cleanly and hash deterministically via `COALESCE(p_actor_id::TEXT, '')`.
- Trigger functions created by `postgres` (`SECURITY DEFINER`) execute as `postgres`, allowing internal invocation of `public.write_audit_log(...)` even though `PUBLIC`/`anon`/`authenticated`/`service_role` execution is revoked.

---

## 5. Trigger-Function Ownership & Privilege Analysis
- Both `public.set_business_settings_updated_by()` and `public.audit_business_settings_update()` will be owned by the migration role (`postgres`) on `supabase db push`, with `SECURITY DEFINER` and `SET search_path = ''`.
- **Updated in Check 6:** Explicitly revoked `EXECUTE` from `PUBLIC, anon, authenticated, service_role` on both trigger functions (lines 127–128 of `001500`).

---

## 6. Business Settings `SELECT` Exposure (Verified Facts)
- Live RLS on `public.business_settings`:
  - `business_settings_select_authenticated`: `FOR SELECT TO authenticated USING (auth.uid() IS NOT NULL)` — exposes all 17 columns (including `central_hub_address`, `operational_phone`, `escalation_email`, `dawn_cutoff_buffer_minutes`, `updated_by`) to Retailers, `ACCOUNTS_EXECUTIVE`, `DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR`, and `SUPER_ADMIN`.
  - `business_settings_update_super_admin`: `FOR UPDATE TO authenticated USING (has_admin_role(ARRAY['SUPER_ADMIN'])) WITH CHECK (...)` — restricts `UPDATE` strictly to active `SUPER_ADMIN`.
  - `anon`: Zero table grants (`SELECT` and `UPDATE` blocked).

---

## 7. Proposed `SELECT`-Policy Hardening Migration (NOT Executed, Staged Outside `supabase/migrations/`)
Saved separately at [PROPOSED_business_settings_select_hardening.sql](file:///d:/FreeLancing/YOG%20milk/YOG_MILK/docs/phase-6-backend-integration/PROPOSED_business_settings_select_hardening.sql) so it does not interfere with `001500`. It replaces `business_settings_select_authenticated` with `business_settings_select_admin_only` (`is_admin_staff()`), preserves `SUPER_ADMIN` `UPDATE`, and provides a narrowly scoped `get_public_business_info()` RPC omitting `updated_by`, `escalation_email`, `operational_phone`, `central_hub_address`, and `dawn_cutoff_buffer_minutes`.

---

## 8. Final SQL Syntax Verification (Static)
- Re-read `supabase/migrations/20261201001500_business_settings_audit_trigger.sql` (lines 1–140) in full after adding `service_role` revocations.
- Verified `CREATE OR REPLACE FUNCTION`, `DECLARE`/`BEGIN`/`END`, `IF`/`ELSIF`/`ELSE`/`END IF`, `DROP TRIGGER IF EXISTS`/`CREATE TRIGGER`, `REVOKE ALL ON FUNCTION ... FROM PUBLIC, anon, authenticated, service_role`, and `write_audit_log(...)` 10-argument signature.
- *Note:* Live PostgreSQL `CREATE` compilation has **not** run yet (migration not executed).

---

## 9. Final Migration SHA-256
- **File:** `supabase/migrations/20261201001500_business_settings_audit_trigger.sql`
- **SHA-256:** `1464F1EE4FED07862FFEA1A9B0566E4DDE7EE5E6B8DEC1843FA6BAF7809B7B0B`

---

## 10. Development Migration History Confirmation
- Verified on `yog-milk-development` (`vnojbpbldezaxiszzgpc`) via `supabase_migrations.schema_migrations`: latest applied migration is `20261201001400` (`phase_6_admin_rbac_alignment`). No migration beyond `001400` has been applied.

---

## 11. Explicit Recommendation
**APPROVED FOR DEVELOPMENT EXECUTION** — Migration `20261201001500_business_settings_audit_trigger.sql` (SHA-256 `1464F1EE4FED07862FFEA1A9B0566E4DDE7EE5E6B8DEC1843FA6BAF7809B7B0B`) is security-verified and ready for `yog-milk-development` (`vnojbpbldezaxiszzgpc`) upon your explicit execution instruction.
