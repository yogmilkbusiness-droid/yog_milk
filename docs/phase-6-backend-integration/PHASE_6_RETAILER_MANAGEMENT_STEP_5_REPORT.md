# Phase 6 — Retailer Management — Step 5 Implementation & Audit Report
**Module:** Admin Dashboard (`yog_milk_admin`) — Retailer Editing, Data Integrity & Audit Strategy  
**Route:** `/retailers/[id]` (`yog_milk_admin/app/(dashboard)/retailers/[id]/page.tsx`)  
**Supabase Project:** `yog-milk-development` (`vnojbpbldezaxiszzgpc`)  
**Date:** 2026-12-02  
**Status:** Complete (Pending Owner Review & Approval Before Step 6)

---

## 1. What Was Inspected

- `AGENTS.md` and Step 1–4 implementation reports (`PHASE_6_RETAILER_MANAGEMENT_STEP_1_REPORT.md` through `STEP_4_REPORT.md`).
- Admin code: `lib/contracts/retailer.ts`, `lib/repositories/retailers-repository.ts`, `lib/services/retailers-service.ts`, `lib/auth/admin-rbac.ts`, `components/features/retailers/RetailerEditModal.tsx`, `RetailerApprovalModal.tsx`, `RetailerDocumentModal.tsx`, and `app/(dashboard)/retailers/[id]/page.tsx`.
- PostgreSQL schema & migrations (`supabase/migrations/`):
  - `20261130000100_initial_schema.sql` (`public.retailers` columns and constraints)
  - `20261130000300_functions_and_triggers.sql` (`is_admin_staff`, `write_audit_log`, `admin_update_retailer_status`)
  - `20261130000400_rls_policies.sql` (`retailers_select_own_or_admin`, `retailers_insert_own_signup`, `retailers_update_own_or_admin`)
  - `20261201000800_phase_5_1_hardening.sql` (`admin_verify_retailer_document`)
  - `20261201001300_phase_5_2_3_trigger_bypass_fix.sql` (`protect_retailer_privileged_columns`)
  - `20261201001400_phase_6_admin_rbac_alignment.sql` (Admin RBAC alignment)
  - `20261201001500_business_settings_audit_trigger.sql` (reference pattern for DB-controlled audit triggers)
- Live `yog-milk-development` (`vnojbpbldezaxiszzgpc`) queries against `pg_policies` and `pg_trigger` for `public.retailers`.

---

## 2. What Was Implemented

| File | Action | Purpose |
| :--- | :--- | :--- |
| `yog_milk_admin/lib/services/retailers-service.ts` | Modified | Extended `PRIVILEGED_KEYS` to also explicitly block `id`, `userId`, `user_id`, `registeredAt`, `registered_at`, `createdAt`, `created_at`, `updatedAt`, and `updated_at` in `updateInfo()`. |
| `yog_milk_admin/components/features/retailers/RetailerEditModal.tsx` | Modified | Added `area`, `city`, and `pincode` to `RetailerEditFormPayload`; wired client-side Zod validation (`retailerInfoUpdateSchema`) with per-field error messages, duplicate-submission prevention, disabled inputs during submission, preservation of existing custom `deliverySlot` values, and an explicit UI notice documenting that direct `public.retailers` edits are not yet written to `audit_logs` or `retailer_timeline_events`. |
| `yog_milk_admin/app/(dashboard)/retailers/[id]/page.tsx` | Modified | Wired `RetailerEditFormPayload` to `handleSaveInfo` and added a dismissible success banner (`actionSuccess`) upon successful profile update. |
| `docs/phase-6-backend-integration/PHASE_6_RETAILER_MANAGEMENT_STEP_5_REPORT.md` | Created | This Step 5 report. |

---

## 3. Editable Fields & Validation Rules

### Fields Exposed in `RetailerEditModal` (All Verified in `public.retailers`)
| UI Field | DB Column | DB Constraint | Application Validation (`retailerInfoUpdateSchema`) |
| :--- | :--- | :--- | :--- |
| Business / Outlet Name | `business_name` | `TEXT NOT NULL` | Trimmed string, min 2 characters |
| Owner / Attendant Name | `owner_name` | `TEXT NOT NULL` | Trimmed string, min 2 characters |
| Phone Number | `phone` | `TEXT NOT NULL UNIQUE` | Regex `/^\+?[0-9\s-]{8,18}$/`; DB `23505` mapped to `CONFLICT` |
| Email Address | `email` | `TEXT` (nullable) | Valid email if non-empty; empty string normalized to `null` |
| Delivery Address | `delivery_address` | `TEXT NOT NULL` | Trimmed string, min 3 characters |
| Area | `area` | `TEXT NOT NULL` | Trimmed string, min 2 characters |
| City | `city` | `TEXT NOT NULL` | Trimmed string, min 2 characters |
| Pincode | `pincode` | `TEXT NOT NULL` | Exact 6-digit numeric string (`/^\d{6}$/`) |
| Dawn Delivery Slot | `delivery_slot` | `TEXT NOT NULL` | Trimmed string, min 2 characters |

### Immutable / Privileged Columns Blocked from Edit Workflow
- Rejected by `RetailersService.updateInfo()` (`PRIVILEGED_KEYS` + Zod `.strict()`), omitted from `mapEditableFieldsToRow()`, and guarded for non-admins by `protect_retailer_privileged_columns()`:
  - `id`, `user_id`, `account_code`, `approval_status`, `hold_reason`, `has_pending_payment_block`, `verified_at`, `verified_by`, `registered_at`, `created_at`, `updated_at`.
- Existing untouched optional/non-privileged columns (`business_type`, `fssai_number`, `shop_address`, `district`, `state`, `booth_number`, `daily_milk_demand_liters`) are omitted from the update payload and never overwritten with `null`.

---

## 4. Permission Behavior (UI vs. Database)

- **UI Layer (`lib/auth/admin-rbac.ts`):** `permissions.canManageRetailers` is `TRUE` only for `SUPER_ADMIN` and `ACCOUNTS_EXECUTIVE`. `DISPATCH_COORDINATOR` and `WAREHOUSE_SUPERVISOR` do not see the **Edit Account** button or modal.
- **Database Layer (Verified on `vnojbpbldezaxiszzgpc`):**
  - `retailers_update_own_or_admin` RLS policy currently allows `UPDATE` when `user_id = auth.uid() OR public.is_admin_staff()`.
  - `public.is_admin_staff()` returns `TRUE` for **any** active row in `public.user_roles` (meaning `DISPATCH_COORDINATOR` and `WAREHOUSE_SUPERVISOR` pass RLS for `UPDATE public.retailers` at the SQL layer, unlike `admin_update_retailer_status` and `admin_verify_retailer_document` which enforce `SUPER_ADMIN` / `ACCOUNTS_EXECUTIVE`).
  - `protect_retailer_privileged_columns()` prevents retailers (`!is_admin_staff()`) from modifying privileged columns, and allows `is_admin_staff()` to update `retailers` rows.

---

## 5. Audit Logging & Timeline Findings

- **Verified Live Triggers on `public.retailers`:**
  1. `trg_protect_retailer_cols` (`protect_retailer_privileged_columns()`)
  2. `trg_retailers_assign_account_code` (`assign_retailer_account_code_on_insert()`)
  3. `trg_retailers_updated_at` (`set_updated_at()`)
- **Audit Limitation (Verified):**
  - There is **no** `admin_update_retailer_info` RPC and **no** audit trigger on `public.retailers` `UPDATE`.
  - `public.write_audit_log(...)` has `REVOKE ALL ... FROM PUBLIC, anon, authenticated` and can only be invoked inside `SECURITY DEFINER` database functions/triggers.
  - Consequently, direct `UPDATE public.retailers` via `RetailerEditModal` **does not** create rows in `public.audit_logs`.
- **Timeline Limitation (Verified):**
  - `admin_update_retailer_status` and `admin_verify_retailer_document` both insert into `public.retailer_timeline_events` and `public.audit_logs`.
  - Direct profile edits to `public.retailers` **do not** insert into `public.retailer_timeline_events`, and no frontend-fabricated timeline or audit entries were added.

---

## 6. Test Commands & Actual Results

| Check | Command | Result | Notes |
| :--- | :--- | :--- | :--- |
| TypeScript | `npm run typecheck` (`tsc --noEmit`) | **Passed (Exit 0)** | 0 errors |
| ESLint | `npm run lint` (`next lint`) | **Passed (Exit 0)** | 0 errors; 0 warnings in Step 5 files; 4 pre-existing `<img>` warnings in catalog files |
| Production Build | `npm run build` (`next build`) | **Passed (Exit 0)** | All 18 routes compiled; `/retailers/[id]` at `16.8 kB` (`211 kB` First Load JS) |
| Live DB Trigger & Policy Inspection | `npx supabase db query --linked --read-only` | **Passed (Exit 0)** | Confirmed 3 triggers and 3 RLS policies on `public.retailers` |

### Unverified / Remaining QA Items (Requires Logged-In Browser Session)
- Interactive browser walkthrough of `RetailerEditModal`:
  1. Editing `businessName`, `ownerName`, `phone`, `email`, `deliveryAddress`, `area`, `city`, `pincode`, `deliverySlot` as `SUPER_ADMIN` / `ACCOUNTS_EXECUTIVE` and confirming persistence across page reload.
  2. Triggering field-level validation errors (short name, invalid phone, invalid email, non-6-digit pincode) and duplicate phone conflict (`23505`).
  3. Confirming read-only roles (`DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR`) do not see the **Edit Account** control.

---

## 7. Recommendations Requiring Separate Approval (No Schema Changes Made Here)

1. **Database Audit Trigger or Audited RPC for `public.retailers` Profile Updates (Recommended):**
   - Introduce a forward-only migration (modeled after `20261201001500_business_settings_audit_trigger.sql` or a dedicated `SECURITY DEFINER` RPC `admin_update_retailer_profile(...)`) that:
     - Calls `public.write_audit_log(...)` with `auth.uid()`, actor name/role, `RETAILER`, `retailer_id`, changed old/new JSONB values, and timestamp whenever non-trivial columns on `public.retailers` change.
     - Optionally records a `VERIFICATION` / profile-update entry in `public.retailer_timeline_events` when modified by an admin.
2. **Tighten Admin `UPDATE` Authorization on `public.retailers`:**
   - Align `retailers_update_own_or_admin` (or the recommended `admin_update_retailer_profile` RPC) so administrative edits require `has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE'])`, matching `admin_update_retailer_status` and `admin_verify_retailer_document`.

---

## 8. Next Step

**STOPPED after Step 5.** Awaiting your review and explicit approval before proceeding to **Step 6**.
