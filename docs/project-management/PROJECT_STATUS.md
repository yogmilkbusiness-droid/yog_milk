# YOG MILK — Project Status Snapshot

*Last Updated: 2026-12-02*

## 1. Current Position
- **Active Top-Level Phase:** Milestone 5 — Complete Business Platform (`YM-016` Notifications Integration implemented; `YM-013`–`YM-015` financial modules complete; ready for `YM-017` Razorpay / `YM-018` MSG91 OTP).
- **Current Milestone:** `YM-016` (Notifications Integration: Flutter FCM + live inbox + Realtime, Admin `/notifications`, and `send-push-notification` Edge Function) completed.
- **Supabase Cloud Project:** `yog-milk-development` (`vnojbpbldezaxiszzgpc`), 23 migrations applied (`20261130000100`–`20261202002300`).

---

## 2. Module Status Breakdown

### Completed & Live-Connected Modules
- **Supabase PostgreSQL Foundation:** 24 base tables, 13 enums, 41 functions/RPCs, 26 triggers, 4 views, 4 storage buckets, `health` Edge Function, `20261202002100_order_idempotency_key.sql`.
- **Admin Authentication & RBAC:** `/login`, `/reset-password`, `middleware.ts`, `AuthContext.tsx`, `admin-rbac.ts` (live Supabase Auth + `user_roles` + `profiles`).
- **Admin Business Settings (`/settings`):** `BUSINESS` and `DISPATCH_DEFAULTS` tabs connected to `business_settings` via `BusinessSettingsService` + audit trigger.
- **Admin Retailer Management (`/retailers`, `/retailers/[id]`):** Listing, 360° profile, scoped Orders/Payments/Invoices/Deliveries tabs, private document preview & verification (`admin_verify_retailer_document`), status updates (`admin_update_retailer_status`), and audited profile editing (`admin_update_retailer_profile`).
- **Admin Catalog & Category Management (`/catalog`):** Live `categories`, `products`, and `product-images` Storage upload via `CatalogService` + `SupabaseCatalogRepository` (`SUPER_ADMIN` / `WAREHOUSE_SUPERVISOR` RBAC gated).
- **Admin Ordering Schedule & Header Gate (`/schedule`, `Header.tsx`):** Live `ordering_schedules`, `ordering_schedule_exceptions`, `is_ordering_window_open()` per-day DB evaluation (`20261202002000`), and live IST `Header.tsx` gate badge.
- **Admin Order Management (`/orders`):** Live `orders`, `order_items`, `order_status_history`, `deliveries`, `invoices` via `OrdersService` + `SupabaseOrdersRepository` with server-side pagination/filtering/sorting, `admin_advance_order_status()`, `cancel_order_atomic()`, RBAC transition checks, and Realtime `orders` sync (`YM-011`).
- **Admin Delivery Dispatch (`/deliveries`):** Live `deliveries` + `delivery_status_history` via `DeliveriesService` + `SupabaseDeliveriesRepository` with KPI stats, server-side pagination/search/filtering/sorting, Kanban & Manifest Table views, `assign_delivery_driver()`, `update_delivery_status()`, RBAC, and Realtime `deliveries` sync (`YM-012`).
- **Admin Manual COD & Payment Ledger (`/payments`):** Live `payments` + `payment_transactions` via `PaymentsService` + `SupabasePaymentsRepository` with backend-derived KPI cards, server-side pagination/search/filtering, `PaymentDetailDrawer` transaction ledger, `record_manual_payment()` RPC recording, `SUPER_ADMIN` / `ACCOUNTS_EXECUTIVE` RBAC gating, and Realtime `orders` sync (`YM-013`).
- **Flutter Retailer App (`yog_milk_retailer`):** Supabase Auth & Registration (`YM-019`), live read-only Catalog (`YM-020`), live IST Ordering Schedule Gate (`YM-020`), live Cart/COD Checkout/Orders (`YM-021`), and live `DeliveryTrackingScreen` with `delivery_status_history` timeline & Realtime `deliveries` sync (`YM-012`) are implemented.

### In-Progress / Mock-Backed Modules
- **Admin Remaining Modules (`yog_milk_admin`):** `/`, `/invoices`, `/notifications`, `/reports`, `/audit`, `/settings` (`STAFF_RBAC` tab), and `Sidebar` badges / `Header` search / `NotificationPanel` still read from `lib/mock/*`.
- **Flutter Remaining Modules (`yog_milk_retailer`):** Payments/Razorpay, Invoices, Notifications, and Purchases still use `lib/src/core/mock_engine/`.
- **Edge Functions:** `create-razorpay-order`, `razorpay-webhook`, `send-push-notification`, `send-sms-msg91` not yet implemented.

### Blocked Modules (Owner Input / Keys Pending)
- Live Razorpay checkout & webhooks (pending `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`, refund/partial-payment policy).
- Live SMS OTP & FCM push (pending `MSG91_AUTH_KEY`, `MSG91_TEMPLATE_ID`, `FIREBASE_SERVICE_ACCOUNT_JSON`).
- Legal/financial settings values (`fssai_license_number`, production ordering hours/holidays, COD cap).

---

## 3. Next Recommended Task
- **Task ID:** `YM-014` (Admin Non-GST Invoices Live Integration) or `YM-017` (Razorpay Edge Functions, pending Razorpay credentials).
