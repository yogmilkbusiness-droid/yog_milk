# YOG MILK — Phase 6 Retailer Management Implementation Plan (`PHASE_6_RETAILER_MANAGEMENT_IMPLEMENTATION_PLAN.md`)
*Date: 1 December 2026 | Target: `yog_milk_admin` (`/retailers`, `/retailers/[id]`) + `yog-milk-development` (`vnojbpbldezaxiszzgpc`)*
*Mode: Pre-Implementation Inspection & Planning ONLY (No application code or database modified)*

---

## 1. Current Project Status
- **Completed Top-Level Phases:** Phase 1 (Planning), Phase 2 (Execution Planning), Phase 3 (UI/UX Design), Phase 4 (Mock Frontends), Phase 5 (Database Schema, RLS, RPCs & Verification — 16 migrations `000100`–`001600` applied on `vnojbpbldezaxiszzgpc`).
- **Active Phase:** **Phase 6 — Backend Integration**.
  - Completed internal Phase 6 milestones: **Stage 6.1** (Business Settings integration + audit trigger `001500` + `SELECT` hardening `001600`), **Stage 6.2** (Edge Function `_shared/` + `health`), **Stage 6.7a** (`SUPER_ADMIN` provisioned), **Stage 6.7b** (`@supabase/ssr` Auth, `middleware.ts`, `/login`, `/reset-password`, Change Password), **Stage 6.7c** (Live acceptance testing complete; `health` live-JWT CLI test deferred to Stage 6.8).
- **Git State (`main`):** Latest commit `3701c29a phase 4 done`; all Phase 5 migrations, Phase 6 docs, `supabase/functions/`, Stage 6.1, and Stage 6.7b/c files are preserved in the working tree (`M` on `yog_milk_admin/*`, `??` on `docs/`, `supabase/`, `yog_milk_admin/{middleware.ts,app/reset-password,lib/{auth,repositories,services,supabase}}`).

---

## 2. Existing Roadmap Position & Dependencies
- **Assigned Stage (`PHASE_6_IMPLEMENTATION_ROADMAP.md` & `ADMIN_INTEGRATION_PLAN.md`):** **Stage 6.7 — Admin Web Dashboard Integration** (`/retailers` and `/retailers/[id]`).
- **Completed Dependencies:** `20261201001400` RBAC alignment (`admin_update_retailer_status` & `admin_verify_retailer_document` restricted to `SUPER_ADMIN` + `ACCOUNTS_EXECUTIVE`), `@supabase/ssr` Auth & `middleware.ts` (`Stage 6.7b/c`), and `AuthContext.tsx` canonical `AdminRole` state.
- **No Overlapping Work:** Business Settings (`6.1`) and Admin Auth (`6.7a–c`) are already complete and must remain untouched.

---

## 3. Retailer Module Audit (`yog_milk_admin`)
- **Listing Route (`/retailers/page.tsx`):** Reads `getMockRetailers()`, filters by `QuickFilter` (`ALL`, `WAITING_APPROVAL`, `APPROVED`, `SUSPENDED`, `BLOCKED`, `REJECTED`), `routeFilter` (`ROUTE-01`..`ROUTE-05`), and search (`businessName`, `ownerName`, `phone`, `accountCode`, `area`, `city`), sorts (`recent`, `balance`, `orders`), paginates (`PAGE_SIZE = 8`), exports CSV, and opens:
  - `RetailerApprovalModal.tsx` (route allocation + slot + approve)
  - `RetailerConfirmActionModal.tsx` (`SUSPEND`, `ACTIVATE`, `OVERRIDE_BLOCK`, `REJECT`, `DEACTIVATE` with reason)
  - Inline `"Add New Shop"` modal (`createMockRetailer`)
- **Detail Route (`/retailers/[id]/page.tsx`):** 7 tabs (`overview`, `orders`, `payments`, `invoices`, `deliveries`, `analytics`, `timeline`), `RetailerEditModal.tsx`, `RetailerApprovalModal.tsx`, `RetailerConfirmActionModal.tsx`.
  - *Identified UI Gaps:* No async loading skeleton on `/retailers`; `/retailers/[id]` silently falls back to `all[0]` when an ID is not found instead of showing a Not Found state; no document `VERIFIED`/`REJECTED` action buttons wired to `admin_verify_retailer_document()` yet.

---

## 4. Database Mapping (Verified Against `vnojbpbldezaxiszzgpc`)

| Existing UI Operation | Actual Database Source | Required Operation | Authorization |
|---|---|---|---|
| **Retailer listing & KPIs** | `public.retailers` + `public.v_retailer_360_summary` | `SELECT` | Active admin (`is_admin_staff()`) |
| **Retailer 360° details** | `public.retailers`, `v_retailer_360_summary`, `retailer_addresses`, `retailer_documents`, `retailer_timeline_events`, plus read-only `orders`, `payments`, `invoices`, `deliveries` by `retailer_id` | `SELECT` | Active admin (`is_admin_staff()`) |
| **Search & filters** | `retailers` columns: `business_name`, `owner_name`, `phone`, `account_code`, `area`, `city`, `approval_status`, `delivery_slot` | `SELECT` / query (`ilike`, `eq`) | Active admin (`is_admin_staff()`) |
| **Approve / Suspend / Block / Reject / Activate** | `public.admin_update_retailer_status(p_retailer_id, p_status, p_reason)` (`SECURITY DEFINER`) | `RPC` | `SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE` |
| **Verify / Reject Document** | `public.admin_verify_retailer_document(p_document_id, p_status, p_notes)` (`SECURITY DEFINER`) + `retailer-documents` Storage signed URL | `RPC` + `Storage.createSignedUrl` | `SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE` |
| **Edit retailer coordinates** | `public.retailers` (`business_name`, `owner_name`, `phone`, `email`, `delivery_address`, `delivery_slot`, `area`, `city`, `fssai_number`, `daily_milk_demand_liters`) | `UPDATE` | `is_admin_staff()` in RLS (UI gated to `SUPER_ADMIN` & `ACCOUNTS_EXECUTIVE`) |

### Schema-to-UI Discrepancies Resolved
1. **No `assigned_route_id` / `assigned_route_name` columns in `public.retailers`:** Map route filter to `area` / `city` (or `delivery_slot`), and record any route-allocation selection from `RetailerApprovalModal` inside `p_reason` passed to `admin_update_retailer_status()`.
2. **`retailer_status` includes `DEACTIVATED`:** Add `"DEACTIVATED"` to `RetailerApprovalStatus` in `lib/contracts/retailer.ts`.
3. **No admin `INSERT` RLS on `public.retailers`:** Retailers self-register via Phone+OTP (`retailers_insert_own_signup`). Hide/disable the mock `"Add New Shop"` modal with an informational note rather than bypassing `auth.users` / RLS.
4. **No manual `OVERRIDE_BLOCK` bypass:** `has_pending_payment_block` is trigger-maintained by `sync_retailer_pending_payment_block` (`Rule 4.4`). Disable/hide `OVERRIDE_BLOCK` in UI so it does not falsely imply bypassing checkout payment blocks.

---

## 5. RLS & Authorization Assessment
- **`retailers_select_own_or_admin` (`SELECT`), `retailers_update_own_or_admin` (`UPDATE`):** Active admins (`is_admin_staff()`) can read and update non-status fields; `protect_retailer_privileged_columns()` trigger protects `approval_status`, `account_code`, `hold_reason`, `verified_at`, `verified_by`, `has_pending_payment_block`.
- **`admin_update_retailer_status()` & `admin_verify_retailer_document()`:** Enforced inside PostgreSQL (`has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE'])`), writing `retailer_timeline_events`, `notifications`, and hash-chained `audit_logs` atomically.
- **UI Visibility Guard:** Use `permissions?.canManageRetailers` (`SUPER_ADMIN` & `ACCOUNTS_EXECUTIVE` only) to show/hide Approve, Suspend, Reject, Deactivate, Edit, and Document Verification buttons; `DISPATCH_COORDINATOR` & `WAREHOUSE_SUPERVISOR` get read-only access (with DB RPC rejecting any direct mutation).

---

## 6. Required Code Changes (Preserving Existing UI & Design)
- **Create:**
  - `yog_milk_admin/lib/repositories/retailers-repository.ts` (`SupabaseRetailersRepository`: `getAllRetailers`, `getRetailerById`, `updateRetailerStatus`, `verifyRetailerDocument`, `updateRetailerInfo`, `getDocumentSignedUrl`)
  - `yog_milk_admin/lib/services/retailers-service.ts` (Zod validation for edits & status reasons, error classification for `42501` / `P0001` / network / session expiry)
- **Modify:**
  - `yog_milk_admin/lib/contracts/retailer.ts` (add `"DEACTIVATED"`, `storagePath` on `RetailerDocument`)
  - `yog_milk_admin/app/(dashboard)/retailers/page.tsx` (wire to `RetailersService`, add loading skeleton, error/retry banner, empty state, gate mutation buttons via `canManageRetailers`, disable mock `"Add New Shop"` & `"OVERRIDE_BLOCK"`)
  - `yog_milk_admin/app/(dashboard)/retailers/[id]/page.tsx` (wire to `RetailersService`, replace `all[0]` fallback with proper Not Found state, wire document verify/reject & signed URL preview, read-only scoped queries for linked `orders`/`payments`/`invoices`/`deliveries` tabs)
  - `yog_milk_admin/components/features/retailers/RetailerConfirmActionModal.tsx` (async submit + error propagation, remove `OVERRIDE_BLOCK` trigger if disallowed)
  - `yog_milk_admin/components/features/retailers/RetailerEditModal.tsx` (async submit + validation)

---

## 7. Implementation Sequence
1. Update `lib/contracts/retailer.ts`.
2. Implement `lib/repositories/retailers-repository.ts` & `lib/services/retailers-service.ts`.
3. Wire `/retailers/page.tsx` (listing, filters, CSV, approval/status RPCs, loading/error/empty states).
4. Wire `/retailers/[id]/page.tsx` & modals (360° profile, document verification + signed URLs, edit info, Not Found state).
5. Run `npm run typecheck`, `npm run lint`, `npm run build`, and live DB/browser verification.

---

## 8. Testing Strategy & Acceptance Criteria
- **Functional:** Listing & 360° detail load from Supabase; search/filter/sort/pagination work; `SUPER_ADMIN` / `ACCOUNTS_EXECUTIVE` approve/suspend/reject/activate persists across reload and creates `retailer_timeline_events`, `notifications`, and `audit_logs` rows; document verify/reject & signed URL view work; invalid UUID shows Not Found (not another retailer).
- **Authorization:** `DISPATCH_COORDINATOR` and `WAREHOUSE_SUPERVISOR` see read-only UI and receive `Unauthorized` if calling `admin_update_retailer_status` or `admin_verify_retailer_document` directly; Retailers cannot call admin RPCs or read other retailers' rows/docs.
- **Build & Regression:** `tsc --noEmit`, `next lint`, `next build` exit `0`; zero credit/GST fields; zero changes to Flutter or applied migrations.

---

## 9. Risks & Unresolved Dependencies
1. **Empty Live `retailers` Table on Dev:** `yog-milk-development` currently has no production retailer seed rows; functional UI testing will require controlled dev test retailer fixture(s) (or Phone+OTP onboarding in Stage 6.5).
2. **Direct `UPDATE public.retailers` Audit Gap:** `admin_update_retailer_status()` and `admin_verify_retailer_document()` call `write_audit_log()`, whereas direct `UPDATE` on `public.retailers` (from `RetailerEditModal`) does not have an audit trigger yet (can be noted or addressed later with a dedicated migration if desired).
3. **Linked 360° Tabs:** Orders/payments/invoices/deliveries tabs on `/retailers/[id]` will query live `orders`/`payments`/`invoices`/`deliveries` tables (read-only by `retailer_id`), showing clean empty states until Orders/Payments modules are integrated.
