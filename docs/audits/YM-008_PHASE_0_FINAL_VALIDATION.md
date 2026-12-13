# YM-008 — Phase 0 Final Validation Report

**Date:** 2026-12-03  
**Project:** YOG MILK (`yog-milk-development` / `vnojbpbldezaxiszzgpc`)  
**Scope:** Audit Validation Only — **Zero source code, migration, or Supabase config changes were made.**

---

## 1. Complete 24-Table, Storage & RPC Security Validation

All 24 `public` tables have `rowsecurity = true` and **zero `anon` privileges**. On `2026-12-03`, a rolled-back `DO` block executed as `anon` and `authenticated` Retailer A (`f1111111-...01`) vs Retailer B (`f1111111-...02`) on `vnojbpbldezaxiszzgpc` (`ALL_24_TABLES_SEC_PASS`), confirming the following:

| Table | `authenticated` Table ACL | RLS Policies | Intended Access | Executed Test & Result |
|---|---|---|---|---|
| `audit_logs` | `SELECT` | `audit_logs_select_admin_only` | Admin read-only; immutable | **PASS** — Retailer A read `0` rows |
| `business_settings` | `SELECT, UPDATE` | `business_settings_select_admin_only`, `business_settings_update_super_admin` | Admin read; `SUPER_ADMIN` update; retailers use `get_public_business_info()` | **PASS** — Retailer A read `0` rows |
| `categories` | `SELECT, INSERT, UPDATE, DELETE` | `categories_select_visible_or_admin`, `categories_manage_admin` | Retailers read visible; `SUPER_ADMIN`/`WAREHOUSE_SUPERVISOR` manage | **PASS** (policy & ACL verified) |
| `deliveries` | `SELECT` | `deliveries_select_own_or_admin` | Own deliveries or Admin; RPC-only writes | **PASS** — Retailer A read `0` Retailer B rows |
| `delivery_status_history` | `SELECT` | `delivery_status_history_select_own_or_admin` | Own delivery history or Admin | **PASS** — Retailer A read `0` Retailer B rows |
| `device_tokens` | `SELECT, INSERT, UPDATE, DELETE` | `device_tokens_own_all` | Own tokens or Admin; RPC anti-takeover | **PASS** — `0` cross-user reads; Retailer B takeover via `register_device_token()` blocked |
| `invoice_items` | `SELECT` | `invoice_items_select_own_or_admin` | Own invoice items or Admin | **PASS** — Retailer A read `0` Retailer B rows |
| `invoices` | `SELECT` | `invoices_select_own_or_admin` | Own invoices or Admin; RPC-only writes | **PASS** — Retailer A read `0` Retailer B rows |
| `notifications` | `SELECT, INSERT, UPDATE` | `notifications_select_scoped`, `notifications_insert_admin`, `notifications_update_read_own` | Own/approved-broadcast read; own read-state update; Admin insert | **PASS** — Retailer A read `0` Retailer B rows |
| `order_items` | `SELECT` | `order_items_select_own_or_admin` | Own order items or Admin | **PASS** — Retailer A read `0` Retailer B rows |
| `order_status_history` | `SELECT` | `order_status_history_select_own_or_admin` | Own order history or Admin | **PASS** — Retailer A read `0` Retailer B rows |
| `ordering_schedule_exceptions` | `SELECT, INSERT, UPDATE, DELETE` | `ordering_schedule_exceptions_select_authenticated`, `..._manage_admin` | Authenticated read; `SUPER_ADMIN`/`DISPATCH_COORDINATOR` manage | **PASS** (policy & ACL verified) |
| `ordering_schedules` | `SELECT, INSERT, UPDATE, DELETE` | `ordering_schedules_select_authenticated`, `..._manage_admin` | Authenticated read; `SUPER_ADMIN`/`DISPATCH_COORDINATOR` manage | **PASS** (policy & ACL verified) |
| `orders` | `SELECT` | `orders_select_own_or_admin` | Own orders or Admin; `place_retailer_order` RPC only | **PASS** — Retailer A read `0` Retailer B rows |
| `payment_transactions` | `SELECT` | `payment_transactions_select_own_or_admin` | Own tx or Admin; immutable except `service_role` `FAILED -> PAID` | **PASS** — Retailer A read `0` Retailer B rows |
| `payment_webhook_events` | `SELECT` | `payment_webhook_events_admin_only` | `SUPER_ADMIN` read; append-only `service_role` writes | **PASS** — Retailer A read `0` rows |
| `payments` | `SELECT` | `payments_select_own_or_admin` | Own payments or Admin; RPC/service_role writes | **PASS** — Retailer A read `0` Retailer B rows |
| `products` | `SELECT, INSERT, UPDATE, DELETE` | `products_select_active_or_admin`, `products_manage_admin` | Retailers read active; `SUPER_ADMIN`/`WAREHOUSE_SUPERVISOR` manage | **PASS** (policy & ACL verified) |
| `profiles` | `SELECT, INSERT, UPDATE` | `profiles_select_own_or_admin`, `profiles_insert_own`, `profiles_update_own` | Own profile or Admin | **PASS** — Retailer A read `0` Retailer B rows |
| `retailer_addresses` | `SELECT, INSERT, UPDATE, DELETE` | `retailer_addresses_own_all` | Own addresses or Admin | **PASS** — Retailer A read `0` Retailer B rows; own INSERT succeeded; Retailer B INSERT blocked |
| `retailer_documents` | `SELECT, INSERT, UPDATE` | `retailer_docs_select_own_or_admin`, `..._insert_own`, `..._update_admin` | Own upload (`PENDING_REVIEW` only); Admin verify | **PASS** — Retailer A read `0` Retailer B rows |
| `retailer_timeline_events` | `SELECT` | `retailer_timeline_select_own_or_admin`, `..._insert_admin` | Own timeline read; Admin insert | **PASS** — Retailer A read `0` Retailer B rows |
| `retailers` | `SELECT, INSERT, UPDATE` | `retailers_select_own_or_admin`, `retailers_insert_own_signup`, `retailers_update_own_only` | Own signup (`APPROVED`, no payment block); `protect_retailer_privileged_columns` locks status | **PASS** — `anon` blocked; Retailer A read `0` Retailer B rows; self-status update blocked; `SUSPENDED` blocked `is_approved_retailer()` |
| `user_roles` | `SELECT, INSERT, UPDATE, DELETE` | `user_roles_select_own_or_super_admin`, `user_roles_manage_super_admin` | Own read; `SUPER_ADMIN` manage | **PASS** — Retailer A read `0` Retailer B rows |

- **Storage Buckets:** `invoices` (`invoices_read_own_or_admin` tested `0` cross-retailer rows), `payment-receipts` (`SUPER_ADMIN`/`ACCOUNTS_EXECUTIVE` only), `retailer-documents` (folder-scoped own or Admin), `product-images` (public read, `SUPER_ADMIN`/`WAREHOUSE_SUPERVISOR` write).
- **RPCs:** Verified `process_razorpay_payment_event` and `register_razorpay_order` are granted to `service_role` ONLY (Retailer A call failed as expected); `admin_update_retailer_status` rejected Retailer A.

---

## 2. Retailer Registration Without Approval Validation
- `20261203000100_remove_mandatory_retailer_approval.sql` sets `retailers.approval_status` default to `'APPROVED'` and updates `retailers_insert_own_signup` to require `'APPROVED'` + `has_pending_payment_block = false`.
- `is_approved_retailer()` and `place_retailer_order()` enforce `approval_status = 'APPROVED'`, preserving blocking for `SUSPENDED` / `BLOCKED` / `DEACTIVATED` / `REJECTED` accounts.
- Live OTP registration on physical device remains **BLOCKED** until Phase 2 enables Phone Auth / MSG91.

---

## 3. Phase 1 Feature & Requirement Validation
- **Flutter Payments (`P1-05`):** Live DB has `payments` (1:1 with `orders`) and `payment_transactions` (immutable ledger of `COD`, `MANUAL_*`, `RAZORPAY`, `REFUND`) with `SELECT` RLS. Phase 1 must display genuine backend records and remove `"Simulate Paid"` / `"Simulate Admin Depot Cash Settlement"` buttons without implementing Razorpay checkout prematurely.
- **Flutter Addresses (`P1-06`):** `public.retailer_addresses` has 14 columns (`title`, `business_name`, `street`, `area`, `city`, `pincode`, `drop_instructions`, `contact_person`, `contact_phone`, `is_default`), RLS `retailer_addresses_own_all`, and partial unique index `uq_retailer_default_address` (`WHERE is_default = true`). Phase 1 must unset the old default before setting a new default to avoid `23505`.
- **Admin Dashboard (`P1-02`), Reports & Audit (`P1-03`):** Live views `v_admin_dashboard_kpis`, `v_daily_revenue_summary`, `v_top_products_summary`, `v_retailer_360_summary` (`security_invoker = TRUE`) and `public.audit_logs` (`verify_audit_log_chain()`) match all required metrics and audit controls.
- **Admin Staff & RBAC (`P1-04`):** `SUPER_ADMIN` can read/update `user_roles` via RLS, while `profiles` is readable by `is_admin_staff()`. Creating new `auth.users` accounts cannot be done in browser JS without `service_role`; Phase 1 scopes `/settings` Staff tab to listing existing staff and editing roles/`is_active` via `SUPER_ADMIN` RLS.

---

## 4. FCM Secret Exposure Investigation & Safe Correction Plan
- **Confirmed Finding:** Native Dashboard `supabase_functions.http_request` stores `x-webhook-secret` in `pg_trigger` and emits `CREATE TRIGGER ...` to Postgres DDL audit logs when edited in the Dashboard.
- **Correction Plan (Scheduled for Phase 2 `P2-04`, NOT applied now):** Rotate `NOTIFICATION_WEBHOOK_SECRET` into Supabase Vault (`vault.create_secret`) and replace the static trigger header with a `SECURITY DEFINER` trigger reading `vault.decrypted_secrets` and calling `net.http_post(...)`.

---

## 5. Findings Confirmed, Corrected & Newly Discovered
- **Confirmed:** All Phase 0 gaps in Flutter (`PaymentNotifier`, `AddressNotifier`, `tradeLicense`, `PENDING_APPROVAL` copy) and Admin (`/`, `/reports`, `/audit`, `/settings` Staff tab, `Sidebar`, `Header` `⌘K`, `NotificationPanel`) are accurate.
- **Newly Discovered Constraints:**
  1. `uq_retailer_default_address` requires two-step/transactional default address switching in `P1-06`.
  2. `auth.users` creation for new staff requires a `service_role` Edge Function, so `P1-04` safely scopes Staff UI to `user_roles` management of existing users.
  3. `_buildPrototypeSimulationDesk` (`HomeScreen`) should be gated to `!SupabaseBootstrap.isInitialized && kDebugMode` (`P1-07`) rather than breaking existing unit tests.

---

## 6. Recommended Phase 1 Implementation Order
1. `P1-01` — Extract `downloadCsvFile`/`downloadTextFile` to `yog_milk_admin/lib/utils/export.ts`.
2. `P1-02` — Connect Admin `/`, Dashboard widgets, `Sidebar` badges, `Header` `⌘K` search, and `NotificationPanel` to Supabase (and remove `"pending approval"` copy).
3. `P1-03` — Connect Admin `/reports` and `/audit` to `v_*` views and `public.audit_logs`.
4. `P1-04` — Connect Admin `/settings` Staff & RBAC tab to `user_roles` + `profiles`.
5. `P1-05` — Connect Flutter `PaymentNotifier` & `PurchaseAnalyticsController` to `payments` & `payment_transactions`.
6. `P1-06` — Connect Flutter `AddressNotifier` to `retailer_addresses`.
7. `P1-07` — Clean up Flutter `PENDING_APPROVAL` copy, hardcoded `tradeLicense`, and gate prototype simulation desk.

---

## 7. Confirmation
- **No application source code, database migrations, or Supabase configurations were modified during this validation.**
- Updated [YOG_MILK_MASTER_DEVELOPMENT_PLAN.md](file:///d:/FreeLancing/YOG%20milk/YOG_MILK/docs/YOG_MILK_MASTER_DEVELOPMENT_PLAN.md) and created [YM-008_PHASE_0_FINAL_VALIDATION.md](file:///d:/FreeLancing/YOG%20milk/YOG_MILK/docs/audits/YM-008_PHASE_0_FINAL_VALIDATION.md).
- **Stopping here and awaiting your approval before starting Phase 1.**
