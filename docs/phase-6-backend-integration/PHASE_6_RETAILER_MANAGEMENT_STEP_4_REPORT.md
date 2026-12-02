# Phase 6 — Retailer Management — Step 4 Implementation Report
**Module:** Admin Dashboard (`yog_milk_admin`) — Retailer Document Management & Verification  
**Route:** `/retailers/[id]` (`yog_milk_admin/app/(dashboard)/retailers/[id]/page.tsx`)  
**Supabase Project:** `yog-milk-development` (`vnojbpbldezaxiszzgpc`)  
**Date:** 2026-12-02  
**Status:** Complete (Pending Owner Review & Approval Before Step 5)

---

## 1. Objective & Scope Compliance

Step 4 implements private KYC document preview and verification/rejection workflows inside `/retailers/[id]` using the existing `RetailersService` + `SupabaseRetailersRepository`, the private `retailer-documents` Storage bucket, and the `admin_verify_retailer_document` PostgreSQL RPC.

### Scope Boundaries Preserved
- **Did NOT modify** database schema, migrations (`000100`–`001600`), RLS policies, or Storage bucket configuration.
- **Did NOT make** `retailer-documents` public or expose service-role credentials.
- **Did NOT modify** Flutter files, Admin Auth/Middleware, or Business Settings.
- **Did NOT introduce** mock document data, credit management, GST, OTP, MSG91, Razorpay, or FCM.
- **Did NOT commit or push** Git changes.

---

## 2. Files Created & Modified

| File | Action | Purpose |
| :--- | :--- | :--- |
| `yog_milk_admin/components/features/retailers/RetailerDocumentModal.tsx` | Created | Private document preview and verification/rejection modal supporting short-lived signed URLs (300s), manual/error link regeneration, image/PDF/download rendering, confirmation before `VERIFIED`, validated rejection reason (`>= 5` chars) before `REJECTED`, loading state, and error handling. |
| `yog_milk_admin/app/(dashboard)/retailers/[id]/page.tsx` | Modified | Connected `RetailerDocumentModal` to the Overview KYC documents list; added retailer ownership verification checks before signing/verifying, role-gated `Preview`, `Verify`, and `Reject` actions (`permissions?.canManageRetailers`), and live profile/timeline refresh after verification. |
| `docs/phase-6-backend-integration/PHASE_6_RETAILER_MANAGEMENT_STEP_4_REPORT.md` | Created | This Step 4 implementation and verification report. |

---

## 3. Database Tables, RPCs & Storage Configuration

- **Table:** `public.retailer_documents` (`id`, `retailer_id`, `title`, `document_type`, `file_number`, `storage_path`, `status`, `verified_at`, `verified_by`, `created_at`). Note: `retailer_documents` does not have a `verification_notes` column; verification notes are stored in `retailer_timeline_events.description` and `audit_logs.notes`.
- **Enum (`public.document_status`):** `PENDING_REVIEW`, `VERIFIED`, `REJECTED`.
- **RPC (`20261201000800_phase_5_1_hardening.sql`):**
  - `public.admin_verify_retailer_document(p_document_id UUID, p_status public.document_status, p_notes TEXT DEFAULT NULL) RETURNS JSONB`
  - Enforces `has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE'])` and `p_status IN ('VERIFIED', 'REJECTED')`.
- **Storage Bucket (`storage.buckets` verified live on `vnojbpbldezaxiszzgpc`):**
  - `id = 'retailer-documents'`, `public = false`, `file_size_limit = 5242880` (5 MB), `allowed_mime_types = ['image/jpeg', 'image/png', 'image/webp', 'application/pdf']`.
- **Storage RLS (`20261201001400_phase_6_admin_rbac_alignment.sql`):**
  - `retailer_docs_read_own_or_admin`: Allows `SELECT` only for the owning retailer (`current_retailer_id()`) or `has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE'])`.

---

## 4. Signed URL & Secure Preview Implementation

- **Ownership Verification:** Before calling `retailersService.getDocumentUrl(storagePath)`, `handleGetDocumentSignedUrl` verifies that `storagePath` belongs to a document inside the currently selected `retailer.documents` list (which was queried with `.eq("retailer_id", retailerId)`).
- **Short-Lived Transient URLs:** `SupabaseRetailersRepository.getDocumentSignedUrl(storagePath, 300)` requests a 300-second signed URL from `storage.from("retailer-documents")`.
- **No Persistent Storage:** The signed URL is held only in transient React state inside `RetailerDocumentModal` and cleared (`setSignedUrl(null)`) when the modal closes.
- **Expiry & Missing File Handling:** A **Refresh Link** button in the modal header and an `onError` handler on `<img>` / `<iframe>` allow regenerating a fresh signed URL if a link expires or fails to render; missing `storagePath` or storage errors display a clear error banner with retry.
- **Format Support:** Inline `<img>` for `.png`/`.jpg`/`.jpeg`/`.webp`, inline `<iframe>` for `.pdf`, and an explicit **Download Document** link for other formats.

---

## 5. Verification Workflow, Authorization & Audit/Timeline Behavior

- **Verify (`VERIFIED`):** Available on `PENDING_REVIEW` documents; requires explicit confirmation step (`Confirm Verify`) with optional notes before invoking `admin_verify_retailer_document`.
- **Reject (`REJECTED`):** Available on `PENDING_REVIEW` documents; validates a meaningful rejection reason (`>= 5` characters) before invoking `admin_verify_retailer_document`.
- **Authorization:** Both preview (`Preview`) and verification (`Verify`, `Reject`) actions are gated by `permissions?.canManageRetailers` (`SUPER_ADMIN` / `ACCOUNTS_EXECUTIVE`), matching PostgreSQL Storage RLS and RPC authorization. Read-only roles (`DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR`) see document metadata without preview/verify/reject controls.
- **Audit & Timeline (Verified from SQL Definition):**
  - `admin_verify_retailer_document()` atomically updates `retailer_documents`, inserts a `retailer_timeline_events` row (`category = 'VERIFICATION'`), and calls `public.write_audit_log(...)` (`action = 'RETAILER_APPROVED'`, `description = 'Retailer Document Reviewed'`).
  - `admin_verify_retailer_document()` does **not** insert into `public.notifications`.
  - On RPC success, `/retailers/[id]` calls `loadRetailerProfile(true)` to refresh `retailer.documents` and `retailer.timeline` without duplicating records.

---

## 6. Testing & Verification Results

| Check | Command | Result | Notes |
| :--- | :--- | :--- | :--- |
| TypeScript | `npm run typecheck` (`tsc --noEmit`) | **Passed (Exit 0)** | 0 errors |
| ESLint | `npm run lint` (`next lint`) | **Passed (Exit 0)** | 0 errors; 0 warnings in Step 4 files; 4 pre-existing `<img>` warnings in catalog files |
| Production Build | `npm run build` (`next build`) | **Passed (Exit 0)** | Executed with `BypassSandbox: true` after Windows sandbox `EPERM` on `.next` mkdir. `/retailers/[id]` compiled cleanly (`16.1 kB`, `211 kB` First Load JS) |
| Live Storage Bucket Check | `npx supabase db query --linked --read-only` | **Passed (Exit 0)** | Confirmed `retailer-documents` exists with `public = false`, `5242880` byte limit, and image/PDF MIME allowlist |

### Browser Verification & Test-Data Limitation
- **Test-Data Limitation:** As verified earlier against `yog-milk-development` (`vnojbpbldezaxiszzgpc`), `public.retailer_documents` currently contains **0 rows**, so live signed-URL rendering and live RPC `VERIFIED`/`REJECTED` transitions against uploaded Storage objects could not be exercised against pre-existing seed data without inserting test documents/files.
- **Browser Walkthrough:** Ready for interactive browser testing once a test retailer document is uploaded to `retailer-documents/<retailer_id>/...` in `yog-milk-development`.

---

## 7. Git Working-Tree Status

Confirmed via `git status --short`:
- Step 4 added `yog_milk_admin/components/features/retailers/RetailerDocumentModal.tsx` and this report, and modified `yog_milk_admin/app/(dashboard)/retailers/[id]/page.tsx`.
- All prior uncommitted work remains preserved.

---

## 8. Next Step

**STOPPED after Step 4.** Awaiting your review and approval before proceeding to **Step 5 — Retailer Editing, Data Integrity & Audit Strategy**.
