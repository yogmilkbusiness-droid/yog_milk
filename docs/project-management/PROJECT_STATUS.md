# YOG MILK — Project Status Snapshot

*Last Updated: 2026-12-02*

## 1. Current Position
- **Active Top-Level Phase:** Milestone 1 — Admin Foundation (`YM-009` complete; `YM-010` next).
- **Current Milestone:** `YM-009` (Admin Catalog & Category Management) completed and verified on `yog-milk-development` (`vnojbpbldezaxiszzgpc`).
- **Supabase Cloud Project:** `yog-milk-development` (`vnojbpbldezaxiszzgpc`), 19 migrations applied (`20261130000100`–`20261202001900`).

---

## 2. Module Status Breakdown

### Completed & Live-Connected Modules
- **Supabase PostgreSQL Foundation:** 23 tables, 13 enums, 41 RPCs/helpers, 25 triggers, 4 views, 4 storage buckets, `health` Edge Function.
- **Admin Authentication & RBAC:** `/login`, `/reset-password`, `middleware.ts`, `AuthContext.tsx`, `admin-rbac.ts` (live Supabase Auth + `user_roles` + `profiles`).
- **Admin Business Settings (`/settings`):** `BUSINESS` and `DISPATCH_DEFAULTS` tabs connected to `business_settings` via `BusinessSettingsService` + audit trigger.
- **Admin Retailer Management (`/retailers`, `/retailers/[id]`):** Listing, 360° profile, scoped Orders/Payments/Invoices/Deliveries tabs, private document preview & verification (`admin_verify_retailer_document`), status updates (`admin_update_retailer_status`), and audited profile editing (`admin_update_retailer_profile`).
- **Admin Catalog & Category Management (`/catalog`):** Live `categories`, `products`, and `product-images` Storage upload via `CatalogService` + `SupabaseCatalogRepository` (`SUPER_ADMIN` / `WAREHOUSE_SUPERVISOR` RBAC gated).

### In-Progress / Mock-Backed Modules
- **Admin Remaining Modules (`yog_milk_admin`):** `/`, `/schedule`, `/orders`, `/payments`, `/deliveries`, `/invoices`, `/notifications`, `/reports`, `/audit`, `/settings` (`STAFF_RBAC` tab), and `Sidebar`/`Header`/`NotificationPanel` still read from `lib/mock/*`.
- **Flutter Retailer App (`yog_milk_retailer`):** All 26 routes and Riverpod controllers are complete in mock mode (`lib/src/core/mock_engine/`); `supabase_flutter`, `razorpay_flutter`, and `firebase_messaging` are not yet wired.
- **Edge Functions:** `create-razorpay-order`, `razorpay-webhook`, `send-push-notification`, `send-sms-msg91` not yet implemented.

### Blocked Modules (Owner Input / Keys Pending)
- Live Razorpay checkout & webhooks (pending `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`, refund/partial-payment policy).
- Live SMS OTP & FCM push (pending `MSG91_AUTH_KEY`, `MSG91_TEMPLATE_ID`, `FIREBASE_SERVICE_ACCOUNT_JSON`).
- Legal/financial settings values (`fssai_license_number`, production ordering hours/holidays, COD cap).

---

## 3. Next Recommended Task
- **Task ID:** `YM-010` — **Admin Ordering Schedule Live Integration (`/schedule` & Header Gate)**
- **Why Next:** Completes Milestone 1 (Admin Foundation), unlocking Milestone 2 (Flutter live auth + catalog + ordering schedule integration).
