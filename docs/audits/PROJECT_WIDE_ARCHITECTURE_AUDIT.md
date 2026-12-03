# YOG MILK — Project-Wide Architecture Audit

**Audit Date:** 2026-12-02  
**Target Environment:** `yog-milk-development` (Supabase ref `vnojbpbldezaxiszzgpc`) + `yog_milk_admin/` + `yog_milk_retailer/`  
**Scope:** Part A & Part B mandatory pre-`YM-013` architecture, schema, security, and live-vs-mock audit.

---

## 1. Executive Summary

The Yog Milk platform has completed seven live Supabase integration milestones (`YM-009`, `YM-010`, `YM-019`, `YM-020`, `YM-011`, `YM-021`, `YM-012`) across the Next.js Admin Dashboard and Flutter Retailer Application.

**Overall Assessment:** **HEALTHY — Ready for `YM-013` without emergency schema or security surgery.**
- **Database Integrity:** 24 base tables, 41 functions/RPCs, 13 enums, 47 RLS policies, 26 triggers, and 6 Realtime-published tables. Zero duplicate tables or conflicting enums.
- **Security Posture:** All `SECURITY DEFINER` RPCs enforce `SET search_path TO ''`. Admin session verification uses `supabase.auth.getUser()` + `public.user_roles` (`verifyActiveAdminSession`). Zero `service_role`, `sk_live`, or `rzp_live` secrets exist in either frontend codebase.
- **Policy Compliance:** Zero prohibited credit features exist in Supabase, Flutter, or Admin. Non-GST commercial billing rules and the 3-axis independent status triad (Order, Payment, Delivery) are respected.
- **Critical Blockers Found:** **0 Critical** issues. Remaining mock-backed modules are strictly those scheduled for `YM-013` through `YM-018` / `YM-022`+.

---

## 2. Completed Milestones Verification

| Milestone | Scope | Live Backend Integration | Status |
|---|---|---|---|
| `YM-009` | Admin Catalog & Category Management | `catalog-repository.ts` -> `categories`, `products` | Live |
| `YM-010` | Admin Ordering Schedule & Header Gate | `schedule-repository.ts` -> `ordering_schedules`, `ordering_schedule_exceptions` | Live |
| `YM-019` | Flutter Auth & Retailer Registration | `supabase_auth_repository.dart` -> Supabase Auth, `retailers` | Live |
| `YM-020` | Flutter Catalog, Schedule Gate & Home | `supabase_catalog_repository.dart`, `supabase_schedule_repository.dart` | Live |
| `YM-011` | Admin Order Management | `orders-repository.ts`, `orders-service.ts` -> `orders`, `order_items`, `order_status_history` | Live |
| `YM-021` | Flutter Cart, Checkout & Order Placement | `supabase_order_repository.dart`, `order_controller.dart` | Live |
| `YM-012` | Admin & Flutter Delivery Management | `deliveries-repository.ts`, `deliveries-service.ts` -> `deliveries`, `delivery_status_history` | Live |

---

## 3. Supabase Database & Schema Audit (`vnojbpbldezaxiszzgpc`)

### 3.1 Inventory Summary
- **Base Tables (24):** `audit_logs`, `business_settings`, `categories`, `deliveries`, `delivery_status_history`, `device_tokens`, `invoice_items`, `invoices`, `notifications`, `order_items`, `order_status_history`, `ordering_schedule_exceptions`, `ordering_schedules`, `orders`, `payment_transactions`, `payment_webhook_events`, `payments`, `products`, `profiles`, `retailer_addresses`, `retailer_documents`, `retailer_timeline_events`, `retailers`, `user_roles`.
- **Functions / RPCs (41):** Including `record_manual_payment`, `record_payment_refund`, `recompute_order_payment_totals`, `write_audit_log`, `is_admin_staff`, `has_admin_role`.
- **Enums (13):** `admin_role` (`SUPER_ADMIN`, `DISPATCH_COORDINATOR`, `ACCOUNTS_EXECUTIVE`, `WAREHOUSE_SUPERVISOR`), `app_language` (`en`, `hi`, `mr`), `delivery_status`, `document_status`, `document_type`, `invoice_status`, `notification_category`, `notification_priority`, `order_status`, `payment_method` (`COD`, `ONLINE`, `UPI`, `BANK_TRANSFER`), `payment_status` (`PENDING`, `PROCESSING`, `PAID`, `FAILED`, `PARTIALLY_PAID`, `REFUNDED`, `VOIDED`), `payment_tx_type` (`PAYMENT`, `REFUND`), `retailer_status`.
- **RLS Policies (47):** Covering `public` tables and `storage.objects` (`payments_select_own_or_admin`, `payment_transactions_select_own_or_admin`, `payment_webhook_events_admin_only`, `payment_receipts_admin_all`).
- **Triggers (26):** Immutability guards (`trg_payment_tx_immutable`, `trg_webhook_events_immutable`, `trg_audit_logs_immutable`, `trg_order_history_immutable`, `trg_delivery_history_immutable`, `trg_retailer_timeline_immutable`) and rule enforcement (`trg_sync_retailer_pending_block`).
- **Realtime Publication (`supabase_realtime` - 6 tables):** `deliveries`, `notifications`, `ordering_schedule_exceptions`, `ordering_schedules`, `orders`, `retailers`.

### 3.2 `YM-013` Payment Ledger Readiness
- `public.payments` and `public.payment_transactions` already exist with full foreign keys to `orders` and `retailers`, unique receipt constraint `uq_payment_tx_receipt_number`, and immutability triggers on `payment_transactions`.
- `public.record_manual_payment(p_order_id uuid, p_amount numeric, p_payment_method payment_method, p_receipt_number text, p_notes text DEFAULT NULL)` is already implemented as `SECURITY DEFINER` (`search_path=""`), enforcing:
  - `has_admin_role(['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE'])`
  - Mandatory non-empty `p_receipt_number`
  - `orders` row lock (`FOR UPDATE`), blocking cancelled or already `PAID` orders and overpayment (`0 < p_amount <= total_payable - amount_paid`)
  - Immutable `payment_transactions` insert, `payments` update, `recompute_order_payment_totals(p_order_id)`, `order_status_history` (`PAYMENT`), retailer notification, and `write_audit_log`.
- `public.record_payment_refund(p_order_id uuid, p_refund_amount numeric, p_reason text, p_reference text DEFAULT NULL)` also exists for refund recording.
- **Finding:** No new payments table or duplicate RPC is needed for `YM-013`.

---

## 4. Security, RBAC & Compliance Audit

1. **Secrets Scan:** Scanned `yog_milk_admin/` (excluding `node_modules` and `.next`) and `yog_milk_retailer/lib/` for `service_role`, `sk_live`, `rzp_live`, and `SECRET`. **0 matches found.**
2. **Admin Session & RBAC (`yog_milk_admin/lib/auth/admin-rbac.ts`):**
   - `verifyActiveAdminSession` calls `supabase.auth.getUser()` (not `getSession()` alone) and checks `user_roles.is_active` + `profiles`.
   - `getPermissionsForRole` aligns UI visibility with PostgreSQL RBAC (`canRecordPayments`: `SUPER_ADMIN` | `ACCOUNTS_EXECUTIVE`), while PostgreSQL RLS/RPCs remain authoritative.
3. **Zero-Credit Policy Compliance:**
   - Scanned all `.dart` files in `yog_milk_retailer/lib/` and all `.ts`/`.tsx` files in `yog_milk_admin/`.
   - Every occurrence of `credit` refers strictly to policy disclaimers (`No Credit Features`, `Zero-Credit Policy`, `non-credit wholesale terms`), `CreditCard` UI icons, `'Online (Debit/Credit Card)'` label, or `"accredited independent laboratory"`.
   - **Zero credit limits, credit ledgers, or credit wallets exist.**

---

## 5. Application Live vs. Mock Boundary

### 5.1 Admin Web Dashboard (`yog_milk_admin/`)
- **Live on Supabase:** `/catalog`, `/schedule`, `/retailers`, `/retailers/[id]`, `/orders`, `/deliveries` (note: those pages only import `downloadCsvFile` helper from `lib/mock/store-sync.ts`).
- **Still Mock-Backed (Pre-`YM-013`):**
  - `/payments` (`lib/mock/admin-billing-repo.ts`) -> **Target of `YM-013`**
  - `/invoices` (`lib/mock/admin-billing-repo.ts`) -> Target of `YM-014`
  - `/notifications` (`lib/mock/admin-notifications-repo.ts`)
  - `/reports` (`lib/mock/admin-reports-repo.ts`)
  - `/audit` (`lib/mock/admin-audit-repo.ts`)
  - `/settings` (`lib/mock/admin-settings-repo.ts`)
  - `/` Dashboard KPIs (`lib/mock/admin-metrics.ts`, `lib/mock/admin-reports-repo.ts`)
  - `components/layout/Sidebar.tsx` badge counters (`getMockOrders()`, `getMockPayments()`) and `components/layout/Header.tsx` (`getMockInvoices()`)

### 5.2 Flutter Retailer App (`yog_milk_retailer/`)
- **Live on Supabase (with graceful mock fallback if uninitialized):** `auth_controller.dart`, `catalog_controller.dart`, `mock_schedule_repository.dart` / `supabase_schedule_repository.dart`, `order_controller.dart` (`supabase_order_repository.dart`).
- **Mock-Engine Modules (Upcoming Milestones):** `cart_controller.dart` (uses `SupabaseBootstrap.isInitialized` flag for live catalog validation), `address_controller.dart`, `invoice_controller.dart`, `payment_controller.dart`, `notification_controller.dart`, `purchase_analytics_controller.dart`.

---

## 6. Findings & Severity Classification

| ID | Severity | Area | Finding | Recommendation / Status |
|---|---|---|---|---|
| `AUD-001` | **Low** | Supabase Realtime | `payments` and `payment_transactions` are not in `supabase_realtime`, whereas `orders` IS published. | Subscribe `/payments` to `orders` Realtime updates (triggered whenever `recompute_order_payment_totals` updates `orders.payment_status`/`amount_paid`) + explicit Refresh button. No schema change needed. |
| `AUD-002` | **Medium** | Admin Layout (`Sidebar.tsx`, `Header.tsx`) | `Sidebar.tsx` badge counts and `Header.tsx` still read `getMockPayments()` / `getMockOrders()` / `getMockInvoices()`. | Track in `TECHNICAL_DEBT.md` for holistic Admin shell live-sync milestone after `YM-013`/`YM-014`. |
| `AUD-003` | **Low** | Admin CSV Helper | Live pages (`/catalog`, `/orders`, `/deliveries`, `/retailers`) import `downloadCsvFile` from `@/lib/mock/store-sync`. | Pure browser CSV download utility; extract to `@/lib/utils/export.ts` during cleanup milestone. |
| `AUD-004` | **Info** | Flutter Android Build | Known Kotlin DSL build issue (`TD-009`) previously logged; does not affect `flutter analyze` or `flutter test`. | Keep tracked in `TECHNICAL_DEBT.md`. |

---

## 7. Remediation Decision (Part B)

No **Critical** security, schema duplication, or data-integrity defects were found. Therefore, no emergency pre-`YM-013` database migrations or destructive refactors are warranted. Proceed directly to **Part D (`YM-013` Admin Manual COD & Payment Ledger Live Supabase Integration)**.
