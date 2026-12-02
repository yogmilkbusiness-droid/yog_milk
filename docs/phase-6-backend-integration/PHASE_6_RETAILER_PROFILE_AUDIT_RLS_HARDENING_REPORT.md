# Phase 6 — Step 5.1: Retailer Profile Audit & Authorization Hardening Report
**Target Project:** `yog-milk-development` (`vnojbpbldezaxiszzgpc`)  
**Module:** `public.retailers` RLS + `admin_update_retailer_profile(...)` RPC + `yog_milk_admin` Integration  
**Date:** 2026-12-02  
**Status:** Complete (Pending Owner Review & Approval Before Step 6)

---

## 1. Existing Database Behavior (Before Step 5.1)

- `public.retailers` had `UPDATE` RLS policy `"retailers_update_own_or_admin"` allowing `user_id = auth.uid() OR public.is_admin_staff()`.
- `public.is_admin_staff()` checks `EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = auth.uid() AND is_active = TRUE)`, which returned `TRUE` for **all 4 admin roles** (`SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE`, `DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR`).
- Triggers on `public.retailers` were only `trg_protect_retailer_cols`, `trg_retailers_assign_account_code`, and `trg_retailers_updated_at`.
- `SupabaseRetailersRepository.updateRetailerInfo()` executed a direct `.from("retailers").update(...)` without writing to `public.audit_logs` or `public.retailer_timeline_events`.

---

## 2. Security Issues Identified

1. **Unaudited Admin Profile Edits:** Direct `UPDATE public.retailers` bypassed `public.write_audit_log()` and `public.retailer_timeline_events`.
2. **Overly Broad Admin Direct `UPDATE` RLS:** `DISPATCH_COORDINATOR` and `WAREHOUSE_SUPERVISOR` could pass RLS on direct `UPDATE public.retailers` if invoking PostgREST directly outside the UI.

---

## 3. Migrations Created & Applied

1. **`20261202001700_retailer_profile_audit_and_rls_hardening.sql`** (Migration ID: `20261202001700`)
   - Replaced `"retailers_update_own_or_admin"` with `"retailers_update_own_only"` (`USING (user_id = auth.uid() AND NOT public.is_admin_staff())` / `WITH CHECK (user_id = auth.uid() AND NOT public.is_admin_staff())`).
   - Created `public.admin_update_retailer_profile(...)` (`SECURITY DEFINER`, `SET search_path = ''`), revoked `PUBLIC`/`anon`, granted `EXECUTE` to `authenticated`.
2. **`20261202001800_retailer_profile_rpc_partial_validation.sql`** (Migration ID: `20261202001800`)
   - Refined parameter validation inside `admin_update_retailer_profile(...)` so length/format checks run only on parameters explicitly supplied by the caller (`IS NOT NULL` / `*_set = TRUE`), preventing untouched legacy seed values (e.g. `shop_address = 'S'`) from blocking valid partial updates.
3. **`20261202001900_retailer_profile_timeline_category.sql`** (Migration ID: `20261202001900`)
   - Corrected `retailer_timeline_events.category` emitted by `admin_update_retailer_profile(...)` from `'VERIFICATION'` to `'SECURITY'` (an existing allowed value in `retailer_timeline_events_category_check`: `ONBOARDING`, `VERIFICATION`, `ORDER`, `PAYMENT`, `SECURITY`, `DELIVERY`) so administrative profile updates are not misclassified as KYC document or approval verification events.

---

## 4. Exact Functions & Policies Changed

- **Policy Dropped:** `"retailers_update_own_or_admin"` on `public.retailers`.
- **Policy Created:** `"retailers_update_own_only"` on `public.retailers` (`FOR UPDATE TO authenticated`).
  - `SELECT`, `INSERT`, and `DELETE` policies on `public.retailers` and `trg_protect_retailer_cols` were **not** modified.
- **Function Created/Replaced:** `public.admin_update_retailer_profile(...)`.

---

## 5. RPC Signature

```sql
public.admin_update_retailer_profile(
  p_retailer_id UUID,
  p_business_name TEXT DEFAULT NULL,
  p_owner_name TEXT DEFAULT NULL,
  p_phone TEXT DEFAULT NULL,
  p_email TEXT DEFAULT NULL,
  p_email_set BOOLEAN DEFAULT FALSE,
  p_business_type TEXT DEFAULT NULL,
  p_fssai_number TEXT DEFAULT NULL,
  p_fssai_set BOOLEAN DEFAULT FALSE,
  p_shop_address TEXT DEFAULT NULL,
  p_city TEXT DEFAULT NULL,
  p_district TEXT DEFAULT NULL,
  p_district_set BOOLEAN DEFAULT FALSE,
  p_state TEXT DEFAULT NULL,
  p_pincode TEXT DEFAULT NULL,
  p_area TEXT DEFAULT NULL,
  p_delivery_address TEXT DEFAULT NULL,
  p_booth_number TEXT DEFAULT NULL,
  p_booth_set BOOLEAN DEFAULT FALSE,
  p_delivery_slot TEXT DEFAULT NULL,
  p_daily_milk_demand_liters NUMERIC(10,2) DEFAULT NULL
) RETURNS JSONB
```

---

## 6. Authorization Implementation

- Inside `admin_update_retailer_profile(...)`:
  - Verifies `auth.uid() IS NOT NULL AND public.has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE']::public.admin_role[])` (`has_admin_role` requires `is_active = TRUE`).
  - Raises `SQLSTATE '42501'` (`Unauthorized`) for any other authenticated caller (`DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR`, inactive admin, or retailer).
- Privileged/immutable columns (`id`, `user_id`, `account_code`, `approval_status`, `hold_reason`, `has_pending_payment_block`, `verified_at`, `verified_by`, `registered_at`, `created_at`) are not accepted as parameters and are never touched by the `UPDATE`.

---

## 7. Audit Implementation

- Computes field-by-field diff (`IS DISTINCT FROM`) across all 16 permitted profile columns.
- **No-op Protection:** If zero permitted fields changed, returns `{ success: true, changed: false, changed_fields: [] }` without executing `UPDATE` or writing to `audit_logs` or `retailer_timeline_events`.
- **On Meaningful Change:** Calls `public.write_audit_log(...)` inside the same transaction with:
  - `actor_user_id`: `auth.uid()`
  - `actor_name` / `actor_role`: resolved from `public.profiles` and active `public.user_roles`
  - `action_type`: `'RETAILER_PROFILE_UPDATED'`
  - `action_label`: `'Retailer Profile Updated'`
  - `target_entity_type`: `'RETAILER'`
  - `target_entity_id`: `v_retailer.account_code`
  - `before_state` / `after_state`: JSONB containing only changed fields
  - `reason`: `'Updated fields: ' || array_to_string(v_changed_fields, ', ')`

---

## 8. Timeline Implementation

- In the same transaction as `UPDATE` and `write_audit_log()`, inserts one row into `public.retailer_timeline_events`:
  - `retailer_id`: `p_retailer_id`
  - `title`: `'Retailer Profile Updated'`
  - `description`: `'Updated profile fields: ...'`
  - `actor_id`, `actor_name`, `actor_role`
  - `category`: `'SECURITY'` (existing allowed category in `retailer_timeline_events_category_check` and `RetailerTimelineEvent["category"]`; `'VERIFICATION'` is reserved for KYC document & approval verification). If a dedicated `'PROFILE'` category is desired later, it would require a separate approved `CHECK` constraint migration.

---

## 9. Frontend Files Modified

| File | Change |
| :--- | :--- |
| `yog_milk_admin/lib/repositories/retailers-repository.ts` | Replaced direct `.from("retailers").update(...)` in `updateRetailerInfo()` with `this.supabase.rpc("admin_update_retailer_profile", ...)`, removed unused `mapEditableFieldsToRow()`, and classified `P0002` (`NOT_FOUND`) and `22023` (`VALIDATION_ERROR`). |
| `yog_milk_admin/components/features/retailers/RetailerEditModal.tsx` | Updated the informational footer note to reflect server-side validation, Audit Log recording, and Activity Timeline recording. |

---

## 10. Migration Application Result

- `npx supabase db push --linked --yes` applied `20261202001700_retailer_profile_audit_and_rls_hardening.sql`, `20261202001800_retailer_profile_rpc_partial_validation.sql`, and `20261202001900_retailer_profile_timeline_category.sql` to `yog-milk-development` (`vnojbpbldezaxiszzgpc`) with exit code `0`.

---

## 11. Role-by-Role Security Test Results (Live Rolled-Back DB Tests)

Executed against `yog-milk-development` (`vnojbpbldezaxiszzgpc`) inside a rolled-back `DO $$ ... END $$` transaction block using `SET LOCAL ROLE` and `request.jwt.claim.sub`:

| Role / Identity | RPC `admin_update_retailer_profile` | Direct `UPDATE public.retailers` | Status |
| :--- | :--- | :--- | :--- |
| **SUPER_ADMIN** (`7ed97adc-b1f7-4d73-8e92-9caa76c8b086`) | **Allowed** (`changed=true`, `+1` `audit_logs` diff-only `{"area":"A"} -> {"area":"Kothrud"}`, `+1` `retailer_timeline_events` with `category = 'SECURITY'`; partial nullable `p_email_set` set/clear succeeded; no-op `changed=false` with `0` audit/timeline; invalid pincode `22023`; nonexistent ID `P0002`) | **Denied** (`0` rows affected via `retailers_update_own_only`) | **Verified Live** |
| **ACCOUNTS_EXECUTIVE** | Expected **Allowed** per `has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE'])` | Expected **Denied** per `retailers_update_own_only` | **Not Tested Live** (no `ACCOUNTS_EXECUTIVE` user exists in `public.user_roles` on dev DB) |
| **DISPATCH_COORDINATOR** | Expected **Denied** (`42501`) per `has_admin_role` | Expected **Denied** per `retailers_update_own_only` | **Not Tested Live** (no `DISPATCH_COORDINATOR` user exists in `public.user_roles` on dev DB) |
| **WAREHOUSE_SUPERVISOR** | Expected **Denied** (`42501`) per `has_admin_role` | Expected **Denied** per `retailers_update_own_only` | **Not Tested Live** (no `WAREHOUSE_SUPERVISOR` user exists in `public.user_roles` on dev DB) |
| **Retailer Self-Service** (`f1111111-1111-1111-1111-111111111101`) | **Denied** (`42501` insufficient_privilege) | **Allowed** (`1` row for own non-privileged `area`; **Denied** for privileged `approval_status` via `trg_protect_retailer_cols`) | **Verified Live** |
| **Unauthenticated (`anon`)** | **Denied** (`42501` permission denied for function) | **Denied** (`42501` permission denied for table) | **Verified Live** |

---

## 12. Regression Test Results

| Check | Command | Result | Notes |
| :--- | :--- | :--- | :--- |
| TypeScript | `npm run typecheck` (`tsc --noEmit`) | **Passed (Exit 0)** | 0 errors |
| ESLint | `npm run lint` (`next lint`) | **Passed (Exit 0)** | 0 errors; 0 warnings in modified files; 4 pre-existing `<img>` warnings in catalog files |
| Production Build | `npm run build` (`next build`) | **Passed (Exit 0)** | All 18 routes compiled; `/retailers/[id]` at `16.7 kB` (`211 kB` First Load JS) |
| Git Working Tree | `git status --short` | **Cleanly Preserved** | All prior uncommitted changes preserved; no commits or pushes |

---

## 13. Remaining Limitations & QA Items

1. **Missing Non-Super-Admin Test Identities in Dev:** `public.user_roles` on `yog-milk-development` currently contains only `SUPER_ADMIN` rows, so live DB/UI tests for `ACCOUNTS_EXECUTIVE`, `DISPATCH_COORDINATOR`, and `WAREHOUSE_SUPERVISOR` should be executed once test accounts for those roles are provisioned.
2. **Legacy Seed Short Values:** Existing seed rows (e.g. `CONC Shop 1` with `area = 'A'`, `delivery_address = 'S'`) require updating `area` (`>= 2` chars) and `deliveryAddress` (`>= 3` chars) when submitted through `RetailerEditModal` due to strict Zod validation.
3. **Browser E2E Walkthrough:** Interactive browser edit via `RetailerEditModal` and verifying the resulting `RETAILER_PROFILE_UPDATED` entry in `/audit` and the `Activity Timeline` tab remains ready for owner/QA browser verification.

---

## 14. Production Deployment Recommendations

- Apply `20261202001700_retailer_profile_audit_and_rls_hardening.sql`, `20261202001800_retailer_profile_rpc_partial_validation.sql`, and `20261202001900_retailer_profile_timeline_category.sql` in sequence before deploying the updated `yog_milk_admin` build so `admin_update_retailer_profile(...)` is present when the frontend calls it.
- Verify `verify_audit_log_chain()` after deployment to confirm hash-chain integrity across `public.audit_logs`.

---

## 15. Stop Condition

**STOPPED after Step 5.1.** Awaiting your review and explicit approval before proceeding to **Step 6**.
