# YM-004 — Supabase Database & Security Audit

**Audit Date:** 2026-12-03  
**Project:** `yog-milk-development` (`vnojbpbldezaxiszzgpc`), PostgreSQL `17.12.0.002`

---

## 1. Schema & Migration Integrity
- **Applied Migrations:** 24/24 (`20261130000100` through `20261203000100`) match `supabase/migrations/` 1-to-1.
- **Tables (24 total, all `rowsecurity = true`):**
  `audit_logs` (8), `business_settings` (1), `categories` (1), `deliveries` (6), `delivery_status_history`, `device_tokens` (0), `invoice_items`, `invoices` (6), `notifications` (20), `order_items`, `order_status_history`, `ordering_schedule_exceptions`, `ordering_schedules` (1), `orders` (6), `payment_transactions`, `payment_webhook_events`, `payments` (6), `products` (1), `profiles`, `retailer_addresses` (0), `retailer_documents`, `retailer_timeline_events`, `retailers` (6), `user_roles`.
- **Views (4 total, `security_invoker = TRUE`):**
  `v_admin_dashboard_kpis`, `v_retailer_360_summary`, `v_daily_revenue_summary`, `v_top_products_summary`.
- **Storage Buckets (4):**
  - `product-images` (`public: true`)
  - `invoices` (`public: false`, 5 MB, `application/pdf`)
  - `payment-receipts` (`public: false`, 5 MB, image/PDF)
  - `retailer-documents` (`public: false`, 5 MB, image/PDF)
- **Realtime (`supabase_realtime`):**
  `deliveries`, `notifications`, `ordering_schedule_exceptions`, `ordering_schedules`, `orders`, `retailers`.

---

## 2. RLS & Privilege Hardening
- **`anon` Role:** All table/sequence grants revoked (`20261130000400`, `20261201001200`).
- **Tenant Isolation:** Verified via rolled-back `SET LOCAL ROLE authenticated` test on `vnojbpbldezaxiszzgpc` (`2026-12-03`): Retailer A (`f1111111-...01`) returned `0` rows when querying Retailer B's `retailers`, `orders`, `invoices`, and `notifications`.
- **Privileged Field Protection:** `protect_retailer_privileged_columns()` blocks non-admin `UPDATE` of `approval_status`, `has_pending_payment_block`, `account_code`, `hold_reason`, `verified_at`, `verified_by` (verified via rolled-back DB test).
- **Suspension Enforcement:** `is_approved_retailer()` and `place_retailer_order()` require `approval_status = 'APPROVED'`; `SUSPENDED` returns `false` (verified via rolled-back DB test).
- **Append-Only Tables:** `payment_transactions` (only `service_role` may upgrade `FAILED -> PAID` with locked core financial columns) and `payment_webhook_events` (`trg_webhook_events_immutable`).

---

## 3. RPCs, Triggers & Edge Functions
- **Order Placement:** `place_retailer_order` (5-arg with `p_idempotency_key`) enforces `APPROVED` status, `is_ordering_window_open()`, Rule 4.4 pending-payment block, server-side pricing, `is_active`/`is_available`/`is_visible`, and advisory-only `stock_in_crates`.
- **Razorpay RPCs (`service_role` only):** `register_razorpay_order(UUID, TEXT)`, `paise_to_rupees(BIGINT)`, `process_razorpay_payment_event(..., p_amount_paise BIGINT, ...)`.
- **Device Tokens:** `register_device_token`, `deactivate_device_token`, `rotate_device_token` prevent cross-user token takeover.
- **Edge Functions:**
  - `health` (`verify_jwt: true`)
  - `send-push-notification` (`verify_jwt: false`, `x-webhook-secret` constant-time check, `HTTP 200` verified with native webhook `send_push_on_notification_insert`)

---

## 4. Security Findings & Gaps
1. **`[P1]` Missing Razorpay Edge Functions:** `create-razorpay-order` and `razorpay-webhook` (HMAC-SHA256 verification) do not exist yet.
2. **`[P1]` Missing MSG91 Hook / Edge Function:** `send-sms-msg91` does not exist and remote `auth.sms.enable_signup` is `false`.
3. **`[P2]` DDL Audit Log Exposure Risk:** Native Dashboard `supabase_functions.http_request` trigger stores `x-webhook-secret` inside the trigger definition; Postgres DDL audit logs record `CREATE TRIGGER` when edited in the Dashboard.
4. **`[P2]` Historical Approval Remnants:** `retailer_status` enum still contains `'WAITING_APPROVAL'` and `v_admin_dashboard_kpis.pending_approvals_count` still counts `'WAITING_APPROVAL'` (harmless `0` count, safe to retain for historical compatibility).
