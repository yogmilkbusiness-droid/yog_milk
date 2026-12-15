# YM-005 — Frontend-to-Backend Integration Gap Report

**Audit Date:** 2026-12-03

---

## 1. Flutter → Supabase Gaps
1. **Payments (`PaymentNotifier` — `lib/src/core/mock_engine/payment_controller.dart:15`):**
   - Reads only `mockInitialPaymentsList`. No `SupabasePaymentRepository` exists. `payment_history_screen.dart:725-735` and `payment_detail_sheet.dart:222` contain `"Simulate Paid"` / `"Simulate Admin Depot Cash Settlement"` buttons.
2. **Addresses (`AddressNotifier` — `lib/src/core/mock_engine/address_controller.dart`):**
   - Uses `mockInitialAddresses` + `SharedPreferences`. `public.retailer_addresses` (`0` rows) is unused.
3. **Purchase Analytics (`PurchaseAnalyticsController`):**
   - Mixes live `ordersProvider` with mock `paymentsProvider`.
4. **Online Checkout (`CheckoutScreen:1051-1072`):**
   - Blocked in live mode (`YM-017`/`YM-022`); uses 2.6s simulated timer in mock mode.
5. **Business Info (`BusinessInfoScreen:30` & `AccountOnHoldScreen:341,356`):**
   - Hardcoded `const tradeLicense = 'MH-PN-RET-2024-9912'`; simulated support SnackBars.
6. **Prototype Controls (`HomeScreen:180-181,1232-1324`):**
   - `_buildPrototypeSimulationDesk` (`TEST MODE`) remains in `HomeScreen` (only active for schedule when `!isLiveBacked`, and pending-payment toggle).

---

## 2. Admin → Supabase Gaps
1. **Dashboard Home (`/` — `app/(dashboard)/page.tsx` & `components/features/dashboard/*`):**
   - Reads `@/lib/mock/admin-metrics`, `admin-chart-data`, `admin-notifications`, `admin-orders`, `admin-activities` instead of `v_admin_dashboard_kpis`, `v_daily_revenue_summary`, `orders`, and `notifications`.
   - Displays hardcoded `"Today · 29 Oct 2026"`, `"Morning Batch #29A"`, `"Nashik Hub"`, `"schema.sql: 0 bytes"`, and `"{metrics.activeRetailersNewCount} pending approval"`.
2. **Reports (`/reports` — `app/(dashboard)/reports/page.tsx`):**
   - Reads `@/lib/mock/admin-reports-repo` instead of `v_daily_revenue_summary`, `v_top_products_summary`, `v_retailer_360_summary`.
3. **Audit Logs (`/audit` — `app/(dashboard)/audit/page.tsx`):**
   - Reads `@/lib/mock/admin-audit-repo` instead of `public.audit_logs` (`8` rows) & `verify_audit_log_chain()`.
4. **Settings — Staff & RBAC Tab (`/settings` — `app/(dashboard)/settings/page.tsx:48-52,177-211`):**
   - Reads/mutates `@/lib/mock/admin-settings-repo` instead of `public.user_roles` / `profiles`.
5. **Layout Shell (`Sidebar.tsx`, `Header.tsx`, `NotificationPanel.tsx`):**
   - Sidebar badge counts, Header `⌘K` search, and bell `NotificationPanel` read `@/lib/mock/*`.
6. **Utility Coupling:** Six live Admin pages import `downloadCsvFile` / `downloadTextFile` from `@/lib/mock/store-sync`.

---

## 3. Shared Data, Realtime, Storage, Notifications, Payment & Auth Gaps
- **Admin ↔ Flutter Shared Data:** Catalog, Schedule, Orders, Deliveries, Invoices, and In-App Notifications share live PostgreSQL tables; Addresses and Flutter Payments do not.
- **Realtime:** Subscribed in Flutter (`retailers`, `orders`, `deliveries`, `invoices`, `notifications`) and Admin (`/orders`, `/deliveries`, `/payments`, `/invoices`, `/notifications`).
- **Storage:** `product-images`, `invoices`, `retailer-documents` are wired; `payment-receipts` upload in Admin `RecordPaymentModal` should be verified in browser QA.
- **Notifications (FCM):** `send-push-notification` + native webhook `send_push_on_notification_insert` (`HTTP 200` verified); physical Android device token registration (`0` rows) & push delivery are **blocked on Phone Auth / Test OTP**.
- **Payments (Razorpay):** DB RPCs (`register_razorpay_order`, `process_razorpay_payment_event`) exist; **0 Edge Functions** (`create-razorpay-order`, `razorpay-webhook`) exist.
- **Authentication (MSG91):** **0 Edge Functions / SQL hooks** (`send-sms-msg91`) exist; remote `auth.sms.enable_signup = false`.
