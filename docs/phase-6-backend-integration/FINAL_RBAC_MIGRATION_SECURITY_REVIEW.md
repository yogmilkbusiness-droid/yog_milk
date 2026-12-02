# YOG MILK — Final RBAC Migration Security Review (`FINAL_RBAC_MIGRATION_SECURITY_REVIEW.md`)
*Date: 1 December 2026 | Target Migration: `supabase/migrations/20261201001400_phase_6_admin_rbac_alignment.sql` | Target DB: `yog-milk-development` (`vnojbpbldezaxiszzgpc`)*

---

## 1. Complete Migration Review

Inspected `supabase/migrations/20261201001400_phase_6_admin_rbac_alignment.sql` in full, along with baseline migrations `000400_rls_policies.sql`, `000500_storage_policies.sql`, `000800_phase_5_1_hardening.sql`, `000900_phase_5_2_hardening.sql`, and `001200_phase_5_2_3_table_grants.sql`.

| Target Object | Existing Behavior | New Behavior | Exact Role Authorization | Affects Retailers? | Affects Service-Role? | Workflow Break Risk |
|---|---|---|---|---|---|---|
| `public.categories` (`categories_manage_admin`) | `FOR ALL` for `is_admin_staff()` (all 4 roles) | `FOR ALL` for `SUPER_ADMIN`, `WAREHOUSE_SUPERVISOR` | `SUPER_ADMIN`, `WAREHOUSE_SUPERVISOR` (writes); `SELECT` unchanged (`is_visible = TRUE OR is_admin_staff()`) | No | No | Low (matches UI RBAC) |
| `public.products` (`products_manage_admin`) | `FOR ALL` for `is_admin_staff()` (all 4 roles) | `FOR ALL` for `SUPER_ADMIN`, `WAREHOUSE_SUPERVISOR` | `SUPER_ADMIN`, `WAREHOUSE_SUPERVISOR` (writes); `SELECT` unchanged (`is_active = TRUE OR is_admin_staff()`) | No | No | Low (matches UI RBAC) |
| `public.ordering_schedules` (`ordering_schedules_manage_admin`) | `FOR ALL` for `is_admin_staff()` (all 4 roles) | `FOR ALL` for `SUPER_ADMIN`, `DISPATCH_COORDINATOR` | `SUPER_ADMIN`, `DISPATCH_COORDINATOR` (writes); `SELECT` unchanged (`auth.uid() IS NOT NULL`) | No | No | Low (matches approved dispatch ownership) |
| `public.ordering_schedule_exceptions` (`ordering_schedule_exceptions_manage_admin`) | `FOR ALL` for `is_admin_staff()` (all 4 roles) | `FOR ALL` for `SUPER_ADMIN`, `DISPATCH_COORDINATOR` | `SUPER_ADMIN`, `DISPATCH_COORDINATOR` (writes); `SELECT` unchanged (`auth.uid() IS NOT NULL`) | No | No | Low (matches approved dispatch ownership) |
| `storage.objects` (`product_images_admin_write`, `_update`, `_delete`) | `INSERT`/`DELETE` for `is_admin_staff()`, no `UPDATE`, no `..` check on `INSERT` | `INSERT`/`UPDATE`/`DELETE` for `SUPER_ADMIN`, `WAREHOUSE_SUPERVISOR` with `name !~ '\.\.'` | `SUPER_ADMIN`, `WAREHOUSE_SUPERVISOR` (public `SELECT` unchanged) | No | No | None (adds safe upsert `UPDATE`) |
| `storage.objects` (`retailer_docs_read_own_or_admin`, `_upload_own_or_admin`) | Own retailer folder OR `is_admin_staff()` (all 4 roles) | Own retailer folder OR `SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE` | `SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE`, or owning retailer | Preserved (own folder only) | No | Low (matches doc verification ownership) |
| `public.payment_webhook_events` (`payment_webhook_events_admin_only`) | `SELECT` for `SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE` | `SELECT` for `SUPER_ADMIN` only | `SUPER_ADMIN` only | No | No (`service_role` bypasses RLS) | None |
| `public.admin_advance_order_status()` | `is_admin_staff()` for all preparation transitions | Per-transition role check (`PLACED→CONFIRMED` vs `CONFIRMED→PROCESSING→READY_FOR_DELIVERY`) | See Section 3 matrix | No | No | None if UI follows transition workflow |
| `public.assign_delivery_driver()` | `SUPER_ADMIN`, `DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR` | `SUPER_ADMIN`, `DISPATCH_COORDINATOR` | `SUPER_ADMIN`, `DISPATCH_COORDINATOR` (`WAREHOUSE_SUPERVISOR` blocked) | No | No | None (matches approved policy) |
| `public.update_delivery_status()` | `SUPER_ADMIN`, `DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR` for all transitions | `WAREHOUSE_SUPERVISOR` restricted to `PICKED_UP` only; all other transitions require `SUPER_ADMIN` or `DISPATCH_COORDINATOR` | `SUPER_ADMIN`, `DISPATCH_COORDINATOR` (all); `WAREHOUSE_SUPERVISOR` (`ASSIGNED → PICKED_UP` only) | No | No | None (handover preserved) |

---

## 2. Existing vs. Proposed Permissions Summary

- **Unchanged Core Protections:** `user_roles` (`SUPER_ADMIN` only), `business_settings` UPDATE (`SUPER_ADMIN` only), `verify_audit_log_chain()` (`SUPER_ADMIN` only), `record_manual_payment()` / `record_payment_refund()` / `payment-receipts` (`SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE`), `admin_update_retailer_status()` / `admin_verify_retailer_document()` (`SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE`).
- **Tightened in `001400`:** Catalog writes (`SUPER_ADMIN`, `WAREHOUSE_SUPERVISOR`), Schedule writes (`SUPER_ADMIN`, `DISPATCH_COORDINATOR`), `retailer-documents` admin access (`SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE`), `payment_webhook_events` SELECT (`SUPER_ADMIN` only), `admin_advance_order_status()` (per-transition), `assign_delivery_driver()` (removes `WAREHOUSE_SUPERVISOR`), `update_delivery_status()` (`WAREHOUSE_SUPERVISOR` limited to `PICKED_UP`).

---

## 3. Order Transition Permission Matrix

| Transition / Action | RPC / Mechanism | Existing Role Check | Proposed Role Check |
|---|---|---|---|
| `PLACED → CONFIRMED` | `admin_advance_order_status()` | `is_admin_staff()` (any active admin) | `SUPER_ADMIN`, `DISPATCH_COORDINATOR` |
| `CONFIRMED → PROCESSING` | `admin_advance_order_status()` | `is_admin_staff()` (any active admin) | `SUPER_ADMIN`, `WAREHOUSE_SUPERVISOR` |
| `PROCESSING → READY_FOR_DELIVERY` | `admin_advance_order_status()` | `is_admin_staff()` (any active admin) | `SUPER_ADMIN`, `WAREHOUSE_SUPERVISOR` |
| `→ OUT_FOR_DELIVERY / DELIVERED / DELIVERY_FAILED` | `update_delivery_status()` (syncs `orders.order_status`) | `SUPER_ADMIN`, `DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR` | `SUPER_ADMIN`, `DISPATCH_COORDINATOR` (`WAREHOUSE_SUPERVISOR` blocked) |
| `ASSIGNED → PICKED_UP` (Warehouse Handover) | `update_delivery_status()` | `SUPER_ADMIN`, `DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR` | `SUPER_ADMIN`, `DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR` |
| `→ CANCELLED` | `cancel_order_atomic()` *(unchanged)* | Owning retailer (`PLACED` only) OR `is_admin_staff()` | Preserved (not altered in `001400`) |

---

## 4. Storage Security Review

- **`retailer-documents`:** Private bucket. Path check `(storage.foldername(name))[1] = public.current_retailer_id()::TEXT` plus `name !~ '\.\.'` ensures retailers can only read/upload within their own `<retailer_id>/` prefix (`current_retailer_id()` returns `NULL` for non-retailers, failing equality). Admin access is narrowed from all staff to `SUPER_ADMIN` and `ACCOUNTS_EXECUTIVE`.
- **`product-images`:** Public read (`product_images_public_read`) preserved for catalog display. Write (`INSERT`, `UPDATE`, `DELETE`) is narrowed to `SUPER_ADMIN` and `WAREHOUSE_SUPERVISOR`, with `name !~ '\.\.'` enforced on `INSERT` and `UPDATE`.
- **`invoices` & `payment-receipts`:** `invoices` (`SELECT` own or admin) and `payment-receipts` (`SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE` only) remain intact.

---

## 5. Payment Webhook Access Review

- **`payment_webhook_events`:** Table grants in `001200` grant `SELECT` only to `authenticated` (`INSERT`/`UPDATE`/`DELETE` revoked from `authenticated` and `anon`; full access for `service_role`).
- **Resolution:** `ACCOUNTS_EXECUTIVE` reconciles payments via `payments`, `payment_transactions`, `v_daily_revenue_summary`, `record_manual_payment()`, `record_payment_refund()`, and `payment-receipts`. Direct `SELECT` on raw `payment_webhook_events` payloads is restricted to `SUPER_ADMIN` only.
- **Webhook Processing & Idempotency:** `razorpay-webhook` runs with `service_role` (which bypasses RLS) and invokes `process_razorpay_payment_event()` (`SECURITY DEFINER`, `service_role` only). Idempotency and `FAILED → PAID` recovery are completely unaffected.

---

## 6. Compatibility and Regression Risks

- **Zero Historical Edits:** Migrations `000100`–`001300` are untouched.
- **Signature & Privilege Compatibility:** Function signatures and `RETURNS JSONB` types for `admin_advance_order_status`, `assign_delivery_driver`, and `update_delivery_status` are identical; `SECURITY DEFINER`, `SET search_path = ''`, and `REVOKE ALL ... FROM PUBLIC, anon; GRANT EXECUTE ... TO authenticated` are explicitly preserved.
- **Expected Behavioral Change (Not a Regression):** Once applied, any test or admin user attempting `assign_delivery_driver()` as `WAREHOUSE_SUPERVISOR`, or `PLACED → CONFIRMED` as `WAREHOUSE_SUPERVISOR`, or `CONFIRMED → PROCESSING` as `DISPATCH_COORDINATOR`, will now receive an explicit `Unauthorized` exception—which matches the approved RBAC design.

---

## 7. Migration Execution and Recovery Strategy

- **Execution (After Approval):** Apply forward-only via `npx --yes supabase@latest db push --remote` against `yog-milk-development` (`vnojbpbldezaxiszzgpc`), then re-run `supabase/tests/01_database_verification_suite.sql` and RBAC role tests.
- **Recovery / Rollback Strategy:** Because `001400` only replaces RLS policies (`DROP POLICY` + `CREATE POLICY`) and `CREATE OR REPLACE FUNCTION` definitions without altering tables, columns, enums, or data, it is **safely reversible via a new forward corrective migration** restoring the prior `000400`/`000500`/`000800`/`000900` policy expressions and function bodies if ever needed. Never run `supabase db reset` or edit `001400` after it is applied.

---

## 8. Final Assessment

**PASS (Source-Level & Static Verification)** — Ready for execution upon explicit approval.

---

## 9. Post-Edit Verification Record (Before Execution)

- **Reviewed File:** `supabase/migrations/20261201001400_phase_6_admin_rbac_alignment.sql` (483 lines)
- **SHA-256 Hash:** `B4E9AF06DBBB9EE6CD19E4190A622F9140E93490BA9A3712D6D30F2ECC1982B0`

| Verification Layer | Status | Scope & Observations |
|---|---|---|
| **Source-Level Verification** | **PASS** | Re-read lines 1–483 in full. Confirmed: (1) per-transition role checks in `admin_advance_order_status()` (lines 174–183), (2) `payment_webhook_events_admin_only` restricted to `SUPER_ADMIN` (lines 116–120), (3) `product-images` (`INSERT`/`UPDATE`/`DELETE` with `name !~ '\.\.'`) & `retailer-documents` own-folder + `ACCOUNTS_EXECUTIVE` storage policies (lines 54–110), (4) `REVOKE ALL ... FROM PUBLIC, anon` and `GRANT EXECUTE ... TO authenticated` (lines 476–483). Confirmed `GRANT EXECUTE TO authenticated` cannot reach any table read/write or audit log before the initial `auth.uid()` + `has_admin_role()` guard raises an exception. |
| **Static SQL Validation** | **PASS** | Verified `DROP POLICY IF EXISTS` names match `000400`/`000500` with no duplicate policies, all function signatures/return types/`SECURITY DEFINER`/`SET search_path = ''` match `000800`/`000900`, `git status` confirms `000100`–`001300` are unmodified, and retailer/webhook workflows are unaffected. |
| **Actual Database Execution Testing** | **PENDING (NOT EXECUTED)** | Migration has **not** been pushed to `yog-milk-development` (`vnojbpbldezaxiszzgpc`). Runtime PostgreSQL compilation, `01_database_verification_suite.sql`, and live role-matrix tests will run only after explicit execution approval. |
