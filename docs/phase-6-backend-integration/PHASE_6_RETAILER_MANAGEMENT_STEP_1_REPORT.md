# YOG MILK — Phase 6 Retailer Management Step 1 Report (`PHASE_6_RETAILER_MANAGEMENT_STEP_1_REPORT.md`)
*Date: 1 December 2026 | Target: `yog_milk_admin` Foundation + `yog-milk-development` (`vnojbpbldezaxiszzgpc`)*

---

## 1. Files Created & Modified
- **Modified:**
  - `yog_milk_admin/lib/contracts/retailer.ts` — Added `"DEACTIVATED"` to `RetailerApprovalStatus`, added `storagePath` & `verifiedBy` to `RetailerDocument`, added exact 1:1 DB row types (`RetailerRow`, `Retailer360SummaryRow`, `RetailerAddressRow`, `RetailerDocumentRow`, `RetailerTimelineEventRow`), and added `LiveRetailerRecord`, `LiveRetailerDetail`, `RetailerInfoUpdateInput`, `VerifyRetailerDocumentResult`, and `LiveRetailersRepository`. Preserved legacy mock types so `/retailers` and `/retailers/[id]` compile cleanly until Step 2/3.
- **Created:**
  - `yog_milk_admin/lib/repositories/retailers-repository.ts` — `SupabaseRetailersRepository` and `RetailersError`.
  - `yog_milk_admin/lib/services/retailers-service.ts` — `RetailersService` and `retailerInfoUpdateSchema`.
  - `docs/phase-6-backend-integration/PHASE_6_RETAILER_MANAGEMENT_STEP_1_REPORT.md` — This report.
- **Unmodified:** `/retailers`, `/retailers/[id]`, Business Settings, Admin Auth, Flutter app, and all database migrations (`000100`–`001600`).

---

## 2. Repository Methods Implemented (`SupabaseRetailersRepository`)
- `getAllRetailers()` — Authenticates via `auth.getUser()`, queries `public.retailers` + `public.v_retailer_360_summary`, and merges summary metrics.
- `getRetailerById(id)` — Queries `public.retailers` (`maybeSingle`), `public.v_retailer_360_summary`, `public.retailer_addresses`, `public.retailer_documents`, and `public.retailer_timeline_events`; returns `null` if not found.
- `updateRetailerStatus(retailerId, status, reason?)` — Invokes `admin_update_retailer_status` RPC and reloads the updated `LiveRetailerDetail`.
- `verifyRetailerDocument(documentId, status, notes?)` — Invokes `admin_verify_retailer_document` RPC and returns `{ success, documentId, status }`.
- `updateRetailerInfo(retailerId, updates)` — Updates only explicitly whitelisted non-privileged columns on `public.retailers`.
- `getDocumentSignedUrl(storagePath, expiresInSeconds = 300)` — Validates path (no `..`) and creates a signed URL in private bucket `retailer-documents`.

---

## 3. Service Methods & Validations Implemented (`RetailersService`)
- `listRetailers()`, `getRetailerDetail(id)` (UUID validation).
- `updateStatus(retailerId, status, reason?)` — Validates UUID, valid `retailer_status` enum, and requires non-empty `reason` when `status` is `SUSPENDED`, `BLOCKED`, `REJECTED`, or `DEACTIVATED`.
- `verifyDocument(documentId, status, notes?)` — Validates UUID, `VERIFIED | REJECTED`, and requires non-empty `notes` when `status === "REJECTED"`.
- `updateInfo(retailerId, updates)` — Explicitly rejects privileged keys (`approval_status`, `account_code`, `hold_reason`, `verified_at`, `verified_by`, `has_pending_payment_block`), validates fields via strict Zod `retailerInfoUpdateSchema` (phone, email, 6-digit pincode, non-negative `dailyMilkDemandLiters`).
- `getDocumentUrl(storagePath)` — Validates non-empty, traversal-safe path.
- Error classification via `RetailersError` (`UNAUTHENTICATED`, `FORBIDDEN`, `NOT_FOUND`, `VALIDATION_ERROR`, `CONFLICT`, `NETWORK_ERROR`, `DATABASE_ERROR`).

---

## 4. Database Tables, Views & Verified RPC Signatures
- **Tables & Views Used:** `public.retailers`, `public.v_retailer_360_summary`, `public.retailer_addresses`, `public.retailer_documents`, `public.retailer_timeline_events`, and Storage bucket `retailer-documents`.
- **Verified Live RPC Signatures (`vnojbpbldezaxiszzgpc`):**
  - `public.admin_update_retailer_status(p_retailer_id uuid, p_status retailer_status, p_reason text DEFAULT NULL)` → `jsonb`
  - `public.admin_verify_retailer_document(p_document_id uuid, p_status document_status, p_notes text DEFAULT NULL)` → `jsonb`
- **Verified Live Enums:**
  - `retailer_status`: `WAITING_APPROVAL`, `APPROVED`, `SUSPENDED`, `BLOCKED`, `REJECTED`, `DEACTIVATED`
  - `document_status`: `PENDING_REVIEW`, `VERIFIED`, `REJECTED`

---

## 5. Authorization, RLS & Audit Limitations
- **Status & Document RPCs:** Enforced inside PostgreSQL by `has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE'])`, atomically recording `retailer_timeline_events`, `notifications` (on status change), and hash-chained `audit_logs`.
- **Direct Retailer `UPDATE` (`updateRetailerInfo`):** Permitted by `retailers_update_own_or_admin` (`is_admin_staff()`); `trg_protect_retailer_cols` (`protect_retailer_privileged_columns()`) blocks non-admin modification of privileged columns.
- **Audit Limitation (Verified on `vnojbpbldezaxiszzgpc`):** `public.retailers` triggers are `trg_protect_retailer_cols`, `trg_retailers_assign_account_code`, and `trg_retailers_updated_at`. **Direct `UPDATE public.retailers` does NOT write to `public.audit_logs`.** If audit logging for `RetailerEditModal` profile edits is required, a future forward-only migration (similar to `001500` on `business_settings`) should be separately approved.

---

## 6. Unsupported Functionality (Intentionally Excluded)
1. **Admin Retailer Creation (`createMockRetailer`):** No admin `INSERT` RLS exists on `public.retailers` (`retailers_insert_own_signup` requires `user_id = auth.uid()`). Retailers onboard via Flutter Phone+OTP.
2. **Route Allocation (`assignedRouteId` / `assignedRouteName`):** Columns do not exist in `public.retailers`; not stored in `p_reason` or `hold_reason`. Requires a separate approved schema design if needed.
3. **Payment Block Override (`OVERRIDE_BLOCK`):** `has_pending_payment_block` is trigger-maintained (`sync_retailer_pending_payment_block`) per Rule 4.4 and is not overridable.

---

## 7. Tests & Build Results
- `npm run typecheck` (`tsc --noEmit`): **PASS** (`Exit Code: 0`)
- `npm run lint` (`next lint`): **PASS** (`Exit Code: 0`, 0 errors)
- `npm run build` (`next build`): **PASS** (`Exit Code: 0`, `18/18` routes + `Middleware`)
- **Runtime Repository Unit/Live Tests:** Not executed separately (`yog_milk_admin` has no Jest/Vitest runner configured; runtime UI + DB verification will run in Step 2/3).

---

## 8. Git Working-Tree Changes
Preserved all prior uncommitted work; Step 1 touched only `yog_milk_admin/lib/contracts/retailer.ts`, `yog_milk_admin/lib/repositories/retailers-repository.ts`, `yog_milk_admin/lib/services/retailers-service.ts`, and this report.

---

## 9. Stop Condition
**STOPPED after Step 1 Foundation.** `/retailers` and `/retailers/[id]` remain unwired awaiting your approval to proceed to **Step 2: Retailer Listing Integration**.
