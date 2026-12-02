# YOG MILK — Stage 6.1 Final Security Review (`STAGE_6_1_FINAL_SECURITY_REVIEW.md`)
*Date: 1 December 2026 | Target Cloud Project: `yog-milk-development` (`vnojbpbldezaxiszzgpc`)*

---

## 1. Existing Audit Architecture Findings (Verified Facts & Live DB Findings)
- **Live DB (`pg_trigger` on `public.business_settings`):** Only `trg_business_settings_updated_at` (`BEFORE UPDATE ... EXECUTE FUNCTION set_updated_at()`) exists. No `AFTER UPDATE` audit trigger exists.
- **Source Migrations (`000100`–`001400`):** No RPC, trigger, or function calls `public.write_audit_log(...)` for `business_settings` (`SETTINGS_UPDATED` / `SETTINGS`).
- **Duplicate Audit Risk:** Zero. Adding an `AFTER UPDATE` trigger on `public.business_settings` will **not** generate duplicate audit entries, provided no-op updates are skipped.
- **`public.audit_logs` Columns (`000100_initial_schema.sql`):** `id`, `seq_num`, `actor_user_id`, `actor_name`, `actor_role`, `action_type`, `action_label`, `target_entity_type`, `target_entity_id`, `before_state`, `after_state`, `reason`, `ip_address`, `previous_hash`, `tamper_seal_hash`, `created_at`. Append-only immutability enforced by `trg_audit_logs_immutable`.

## 2. Exact `write_audit_log()` Signature & Live Metadata
- **Signature:** `public.write_audit_log(p_actor_id uuid, p_actor_name text, p_actor_role text, p_action_type text, p_action_label text, p_target_type text, p_target_id text, p_before jsonb, p_after jsonb, p_reason text DEFAULT NULL)`
- **Language & Return Type:** `plpgsql` returning `void`
- **Security & Config:** `SECURITY DEFINER`, `SET search_path = ''`, owner `postgres`
- **Privileges (Verified via `has_function_privilege`):** `PUBLIC = false`, `anon = false`, `authenticated = false`, `service_role = false` (callable only from internal triggers and `SECURITY DEFINER` RPCs).
- **Hash Chain:** Acquires `pg_catalog.pg_advisory_xact_lock(90421001)`, computes canonical SHA-256 `tamper_seal_hash` chained from `previous_hash`, and inserts atomically within the caller's transaction.

## 3. Actor Attribution & Role Lookup Review
- **Single-Role Constraint (`000100`):** `public.user_roles` has `user_id UUID NOT NULL UNIQUE REFERENCES public.profiles(id)`. A user can hold **at most one** role row, eliminating multi-role ambiguity; however, `is_active = TRUE` must still be checked so deactivated admins are never attributed as active staff.
- **Defect Identified & Fixed in `001500`:**
  - *Prior bug:* When `auth.uid() IS NULL`, `001500` left `NEW.updated_by` untouched—meaning a DB maintenance `UPDATE` without `updated_by` would inherit `OLD.updated_by` and falsely attribute a system change to the previous `SUPER_ADMIN`, and `COALESCE(v_actor_role, 'ADMIN')` mislabeled system updates as `'ADMIN'`.
  - *Corrected Attribution Model:*
    - **Case A (`auth.uid() IS NOT NULL` — Authenticated `SUPER_ADMIN`):** `BEFORE UPDATE` forces `NEW.updated_by := auth.uid()`. `AFTER UPDATE` queries `profiles.full_name` and `user_roles.role` (`WHERE user_id = auth.uid() AND is_active = TRUE`).
    - **Case B (`is_service_role_context()` — Trusted `service_role`):** `BEFORE UPDATE` sets `NEW.updated_by := NULL` unless `NEW.updated_by` is explicitly changed (`IS DISTINCT FROM OLD.updated_by`) to an active admin in `user_roles`. Otherwise `AFTER UPDATE` records `actor_name = 'Supabase Service Role'`, `actor_role = 'SERVICE_ROLE'`.
    - **Case C (`auth.uid() IS NULL` and not `service_role` — DB Maintenance):** `BEFORE UPDATE` forces `NEW.updated_by := NULL`; `AFTER UPDATE` records `actor_id = NULL`, `actor_name = 'Database Maintenance'`, `actor_role = 'SYSTEM'`.
  - *Frontend Fix:* Removed client-supplied `updated_by` from `SupabaseBusinessSettingsRepository.updateBusinessSettings()`.

## 4. RLS Read/Write Review (`public.business_settings`)
- **`anon`:** Zero table grants (`REVOKE ALL` in `001200`). `SELECT` and `UPDATE` both rejected.
- **Authenticated Retailer / `ACCOUNTS_EXECUTIVE` / `DISPATCH_COORDINATOR` / `WAREHOUSE_SUPERVISOR`:**
  - `SELECT`: **Allowed** (`business_settings_select_authenticated`: `auth.uid() IS NOT NULL`).
  - `UPDATE`: **Rejected** by `business_settings_update_super_admin` (`has_admin_role(ARRAY['SUPER_ADMIN'])`).
- **`SUPER_ADMIN`:** `SELECT` and `UPDATE` both **Allowed**.
- **Sensitivity Finding & Recommendation:** Currently `business_settings_select_authenticated` exposes `central_hub_address`, `operational_phone`, `escalation_email`, `dawn_cutoff_buffer_minutes`, and `updated_by` to all authenticated users (including retailers). Flutter `yog_milk_retailer` currently does not query `business_settings` directly (`place_retailer_order()` reads fees server-side). **Recommendation:** In Stage 6.6/6.7, restrict `business_settings` `SELECT` to `is_admin_staff()` and expose only safe public store/invoice fields via a narrow `v_public_business_info` view if needed by Flutter.

## 5. Field-by-Field Settings Integration Matrix (All 17 Columns)

| Column | Loaded | Displayed in UI | Editable in UI | Saved | Validated | DB Constraints |
|---|---|---|---|---|---|---|
| `id` | Yes | No | No | No | N/A | `PRIMARY KEY CHECK (id = 1)` |
| `firm_name` | Yes | Yes (`BUSINESS`) | Yes | Yes | Zod min 2 | `NOT NULL` |
| `legal_entity_name` | Yes | Yes (`BUSINESS`) | Yes | Yes | Zod min 2 | `NOT NULL` |
| `fssai_license_number` | Yes | Yes (`BUSINESS`, `DISPATCH_DEFAULTS`) | Yes | Yes | Zod min 3 (preserves `PENDING_CONFIGURATION`) | `NOT NULL` |
| `central_hub_address` | Yes | Yes (`BUSINESS`) | Yes | Yes | Zod min 5 | `NOT NULL` |
| `operational_phone` | Yes | Yes (`BUSINESS`) | Yes | Yes | Zod phone or `PENDING_CONFIGURATION` | `NOT NULL` |
| `invoice_subtitle` | Yes | Yes (`BUSINESS`) | Yes | Yes | Zod min 2 | `NOT NULL` |
| `invoice_return_memo` | Yes | Yes (`BUSINESS`) | Yes | Yes | Zod min 2 | `NOT NULL` |
| `default_delivery_slot` | Yes | Yes (`DISPATCH_DEFAULTS`, read-only) | No | No | Zod min 2 (service) | `NOT NULL` |
| `dawn_cutoff_buffer_minutes` | Yes | Yes (`DISPATCH_DEFAULTS`, read-only) | No | No | Zod int >= 0 (service) | `NOT NULL` |
| `strict_non_gst_compliance` | Yes | Yes (`DISPATCH_DEFAULTS`, notice) | No | No | Immutable | `NOT NULL CHECK (= TRUE)` |
| `escalation_email` | Yes | **No** (pending banner only) | **No** | No | Zod email or `PENDING_CONFIGURATION` | `NOT NULL` |
| `delivery_fee` | Yes | **No** | **No** | No | Zod decimal >= 0 | `NOT NULL CHECK (>= 0)` |
| `free_delivery_threshold` | Yes | **No** | **No** | No | Zod decimal >= 0 | `NOT NULL CHECK (>= 0)` |
| `cod_max_order_amount` | Yes | **No** | **No** | No | Zod decimal > 0 or `null` | `CHECK (IS NULL OR > 0)` |
| `updated_by` / `updated_at` | Yes | No | No | Server-set | N/A | FK `profiles(id)` / `NOT NULL` |

## 6. Persistence Test Clarification (Correction to Stage 6.1 Report)
- **Correction:** `business_settings_db_test.sql` executed inside `BEGIN; ... ROLLBACK;`, which verifies **in-transaction RLS enforcement, `CHECK` constraints, and `UPDATE ... RETURNING` behavior**—it does **not** verify committed cross-transaction persistence.
- **Safe Committed Persistence Procedure (For Stage 6.7/6.8 Live Browser/API Test):**
  1. Sign in as an authorized `SUPER_ADMIN` on `/settings`.
  2. Record current `invoice_subtitle` value (`V0`), update to a controlled marker (e.g. `Commercial Invoice / Delivery Memo (Verified)`), reload `/settings` in a fresh request, and verify `V1` is returned from `public.business_settings` and logged in `public.audit_logs`.
  3. Immediately restore `V0` via the same authorized `SUPER_ADMIN` UI/API path, preserving both audit entries (`V0 -> V1` and `V1 -> V0`) without bypassing RLS or triggers.

## 7. Migration Review & Corrected Migration (`001500`)
- **File:** `supabase/migrations/20261201001500_business_settings_audit_trigger.sql` (**NOT executed**)
- **Corrected SHA-256:** `146552EB948BD58CD5EE1C06D7ECC3226A3621834E2F04438D8E384C8D4D8079`
- **Corrections Applied:**
  1. Added `Case A / Case B / Case C` actor attribution in `set_business_settings_updated_by()` and `audit_business_settings_update()`, preventing `OLD.updated_by` inheritance on `service_role` or DB maintenance updates.
  2. Added no-op guard comparing `to_jsonb(OLD) - 'updated_at' - 'updated_by'` vs `to_jsonb(NEW) - 'updated_at' - 'updated_by'` so no-op updates do not pollute `audit_logs`.
  3. Added `AND ur.is_active = TRUE` to role lookup.
  4. Added explicit `REVOKE ALL ON FUNCTION ... FROM PUBLIC, anon, authenticated;` for both trigger functions.

## 8. Files Modified in This Review
- `supabase/migrations/20261201001500_business_settings_audit_trigger.sql` (hardened, **not executed**)
- `yog_milk_admin/lib/repositories/business-settings-repository.ts` (removed browser-supplied `updated_by` from `.update()` payload)
- `docs/phase-6-backend-integration/STAGE_6_1_FINAL_SECURITY_REVIEW.md` (this report)

## 9. Build & Verification Results (Post-Edit)
- `npm run typecheck` (`tsc --noEmit`): **PASS** (exit code `0`)
- `npm run lint` (`next lint`): **PASS** (exit code `0`, 0 errors)
- `npm run build` (`next build`): **PASS** (exit code `0`, `17/17` static pages generated)
- **Live Trigger Execution:** **NOT EXECUTED** (awaiting explicit approval for `001500`).

## 10. Remaining Limitations & Unverified Assumptions
- Four owner-confirmed fields (`fssai_license_number`, `central_hub_address`, `operational_phone`, `escalation_email`) remain `PENDING_CONFIGURATION` on `vnojbpbldezaxiszzgpc`.
- `escalation_email`, `delivery_fee`, `free_delivery_threshold`, and `cod_max_order_amount` are loaded and validated in the service layer, but have no UI inputs in the existing `settings/page.tsx` design (intentionally preserved without UI redesign).
- End-to-end live browser persistence with a real `SUPER_ADMIN` session requires Stage 6.7 (`/login` Supabase Auth) and `.env.local`.

## 11. Explicit Recommendation
**APPROVE** execution of corrected migration `supabase/migrations/20261201001500_business_settings_audit_trigger.sql` (SHA-256 `146552EB948BD58CD5EE1C06D7ECC3226A3621834E2F04438D8E384C8D4D8079`) on `yog-milk-development` (`vnojbpbldezaxiszzgpc`) only, after which we can run a rolled-back trigger verification test.
