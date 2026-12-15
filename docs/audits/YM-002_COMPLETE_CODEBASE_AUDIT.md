# YM-002 — Complete Codebase Audit (Two-Pass Verified)

**Audit Date:** 2026-12-03  
**Scope:** `yog_milk_retailer/`, `yog_milk_admin/`, `supabase/`

---

## 1. Audit Methodology
- **Pass 1:** Three independent inspections across Flutter (`yog_milk_retailer/lib/`), Admin (`yog_milk_admin/`), and Supabase (`supabase/migrations/`, `supabase/functions/`, `supabase/config.toml`).
- **Pass 2:** Independent verification via live read-only queries on `yog-milk-development` (`vnojbpbldezaxiszzgpc`), security/obsolete-feature greps across all runtime directories, and direct line-by-line inspection of conflicting UI copy and mock imports.

---

## 2. Flutter Retailer App (`yog_milk_retailer/`) Findings
1. **Live-Integrated Modules (when `--dart-define` `SUPABASE_URL` & `SUPABASE_ANON_KEY` are provided):**
   - **Auth & Profile:** `SupabaseAuthRepository` (`signInWithOtp`, `verifyOTP`, `resend`, `profiles` upsert, `retailers` insert with `'APPROVED'`, `updateFssaiNumber`, Realtime `retailers` listener).
   - **Catalog:** `SupabaseCatalogRepository` (`categories` where `is_visible = true`, `products` where `is_active = true`).
   - **Ordering Schedule:** `SupabaseScheduleRepository` (`is_ordering_window_open` RPC + `ordering_schedules` + `ordering_schedule_exceptions`).
   - **Orders & Delivery Tracking:** `SupabaseOrderRepository` (`place_retailer_order` RPC with `idempotency_key`, `orders` + nested items/history/deliveries/invoices + Realtime).
   - **Invoices:** `SupabaseInvoiceRepository` (`invoices` + `invoice_items` + signed Storage URLs + `InvoicePdfBuilder` fallback + Realtime).
   - **Notifications & FCM:** `SupabaseNotificationRepository` + `FcmService` (`notifications` + Realtime + `register_device_token` / `deactivate_device_token` RPCs).
2. **Mock / Hardcoded Modules (even in live mode):**
   - **`PaymentNotifier` (`lib/src/core/mock_engine/payment_controller.dart:15`):** 100% `mockInitialPaymentsList`. `payment_history_screen.dart:725-735` and `payment_detail_sheet.dart:222` include `"Simulate Paid"` / `"Simulate Admin Depot Cash Settlement"` buttons.
   - **`AddressNotifier` (`lib/src/core/mock_engine/address_controller.dart`):** 100% `mockInitialAddresses` + `SharedPreferences`; `public.retailer_addresses` has `0` rows.
   - **`PurchaseAnalyticsController` (`lib/src/features/purchases/purchase_analytics_controller.dart`):** Mixes live `ordersProvider` with mock `paymentsProvider`.
   - **`BusinessInfoScreen` (`lib/src/features/account/business_info_screen.dart:30`):** Hardcoded `const tradeLicense = 'MH-PN-RET-2024-9912'`.
   - **`HomeScreen` (`lib/src/features/home/home_screen.dart:180-181, 1232-1324`):** Contains `_buildPrototypeSimulationDesk` (`TEST MODE` switches).
   - **`AccountOnHoldScreen` (`lib/src/features/account/account_on_hold_screen.dart:341, 356`):** Support buttons show `"... (Simulated)"` SnackBars.
   - **`CheckoutScreen` (`lib/src/features/checkout/checkout_screen.dart:1051-1072`):** Blocks online Razorpay in live mode; uses 2.6s simulated timer (`VerifyingPaymentScreen`) in mock mode.
3. **Legacy Approval Copy Remnants:**
   - `retailer_registration_screen.dart:657` still states: *"Upon submission, your account enters PENDING_APPROVAL for central operations verification."*
   - `approval_pending_screen.dart` and `mock_phone_scenarios_sheet.dart` remain on disk (route `/approval-pending` redirects to `/home` in `app_router.dart`).

---

## 3. Admin Dashboard (`yog_milk_admin/`) Findings
1. **Live-Integrated Modules:**
   - **Auth & RBAC:** `middleware.ts`, `AuthContext.tsx`, `admin-rbac.ts`, `app/(dashboard)/layout.tsx`, `/login`, `/reset-password` (Supabase Auth + `user_roles` + `profiles`).
   - **Operational Pages:** `/retailers`, `/retailers/[id]`, `/catalog`, `/orders`, `/payments`, `/deliveries`, `/invoices`, `/notifications`, `/schedule`, and `/settings` (Business Settings tab + Change Password).
2. **Mock / Hardcoded Modules (Critical Audit Discovery):**
   - **`/` Dashboard Home (`app/(dashboard)/page.tsx` & `components/features/dashboard/*`):** Uses `MOCK_DASHBOARD_METRICS` (`@/lib/mock/admin-metrics`), `admin-chart-data`, `admin-notifications`, `admin-orders`, `admin-activities`, and hardcoded strings (`"Today · 29 Oct 2026"`, `"Morning Batch #29A"`, `"Nashik Hub"`, `"{metrics.activeRetailersNewCount} pending approval"` at line 238, `"schema.sql: 0 bytes"`). Live SQL view `v_admin_dashboard_kpis` exists in PostgreSQL (`mtd_revenue: 6300`, `pending_cod_amount: 1750`, `unassigned_deliveries_count: 5`) but is **not used** by `/`!
   - **`/reports` (`app/(dashboard)/reports/page.tsx`):** Uses `@/lib/mock/admin-reports-repo` and hardcoded `"Current Month (Oct 2026)"` / `"FSSAI Central License #11524022000189"`.
   - **`/audit` (`app/(dashboard)/audit/page.tsx`):** Uses `@/lib/mock/admin-audit-repo` instead of `public.audit_logs` (`8` live rows in DB).
   - **`/settings` Staff & RBAC Tab (`app/(dashboard)/settings/page.tsx:48-52, 177-211`):** Uses `@/lib/mock/admin-settings-repo` (`getMockAdminUsers`, `addMockAdminUser`, `updateMockAdminUser`) instead of `public.user_roles` / `profiles`.
   - **Layout Shell (`Sidebar.tsx`, `Header.tsx`, `NotificationPanel.tsx`):** Sidebar badges (`orders`, `payments`, `deliveries`), `Header` `⌘K` search, and `NotificationPanel` bell popover all read from `@/lib/mock/*`!
   - **Shared Utility Coupling:** Six live pages import `downloadCsvFile` / `downloadTextFile` from `@/lib/mock/store-sync`.
   - **Retailer Approval Remnants:** `RetailerApprovalModal.tsx` and `WAITING_APPROVAL` status badge/type definitions remain in `retailers/page.tsx`, `retailers/[id]/page.tsx`, and `retailers-service.ts`.

---

## 4. Supabase Backend (`supabase/`) Findings
- **Applied Migrations:** 24/24 local migrations applied on `vnojbpbldezaxiszzgpc`.
- **Database Integrity:** All 24 tables have `rowsecurity = true`. `place_retailer_order` enforces `approval_status = 'APPROVED'`, `is_ordering_window_open()`, Rule 4.4 pending-payment block, server-side pricing, and advisory-only stock.
- **External Integration Gaps:**
  - **MSG91:** Zero Edge Functions or SQL hooks; `config.toml` `[auth.hook.send_sms]` commented out; remote `auth.sms.enable_signup = false`.
  - **Razorpay:** DB RPCs (`register_razorpay_order`, `process_razorpay_payment_event`) exist, **0 Razorpay Edge Functions** exist.
  - **FCM:** `send-push-notification` Edge Function & native webhook `send_push_on_notification_insert` (`HTTP 200` verified) exist; `0` `device_tokens` registered yet.
