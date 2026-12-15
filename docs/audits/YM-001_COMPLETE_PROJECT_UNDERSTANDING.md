# YM-001 — Complete Project Understanding

**Audit Date:** 2026-12-03  
**Workspace:** `d:\FreeLancing\YOG milk\YOG_MILK` (`main` branch, clean working tree at audit start)  
**Development Supabase Project:** `yog-milk-development` (`vnojbpbldezaxiszzgpc`, PostgreSQL 17.12, `ap-northeast-1`)

---

## 1. Overall Architecture & Application Roots
YOG MILK is a B2B dairy ordering and operations platform targeting dairy retailers and central operations staff. Two client applications share one Supabase PostgreSQL/Auth/Storage/Realtime/Edge-Functions backend:

1. **Flutter Retailer App (`yog_milk_retailer/`):**
   - **Stack:** Flutter / Dart, Riverpod (`StateNotifierProvider`), `GoRouter`, `supabase_flutter`, `firebase_core`, `firebase_messaging`, `flutter_local_notifications`, `pdf`, `printing`, `shared_preferences`.
   - **Runtime Mode Behavior:** Controlled by `SupabaseBootstrap.clientOrNull` (`lib/src/core/supabase/supabase_config.dart`). When `--dart-define=SUPABASE_URL` and `SUPABASE_ANON_KEY` are supplied, Auth, Catalog, Schedule, Orders, Invoices, and Notifications use `Supabase*Repository` classes. When omitted, they fall back to in-memory/`SharedPreferences` mock repositories. **Payments (`PaymentNotifier`) and Addresses (`AddressNotifier`) remain 100% mock/local-only in all modes.**
2. **Next.js Admin Dashboard (`yog_milk_admin/`):**
   - **Stack:** Next.js 14.2.20 (App Router), React, TypeScript, Tailwind CSS, `@supabase/ssr`, `@supabase/supabase-js`, `zod`, `jspdf`, `lucide-react`.
   - **Runtime Mode Behavior:** Server middleware (`middleware.ts`) and `AuthContext.tsx` enforce live Supabase Auth + `user_roles` RBAC (`SUPER_ADMIN`, `DISPATCH_COORDINATOR`, `ACCOUNTS_EXECUTIVE`, `WAREHOUSE_SUPERVISOR`). Operational pages (`/retailers`, `/retailers/[id]`, `/catalog`, `/orders`, `/payments`, `/deliveries`, `/invoices`, `/notifications`, `/schedule`, and the Business Settings tab of `/settings`) are wired to Supabase. **However, `/` (Dashboard Home), `/reports`, `/audit`, `/settings` (Staff & RBAC tab), `Sidebar` badge counts, `Header` `⌘K` search, and `NotificationPanel` still use `@/lib/mock/*`.**
3. **Supabase Backend (`supabase/`):**
   - **Migrations:** 24 forward-only SQL migrations (`20261130000100` through `20261203000100`), all 24 applied 1:1 on `vnojbpbldezaxiszzgpc`.
   - **Database:** 24 RLS-enabled tables, 4 `security_invoker` reporting views, 43 functions/RPCs, 39 RLS policies, 27 triggers, 4 Storage buckets (`product-images` public; `retailer-documents`, `invoices`, `payment-receipts` private), 6 Realtime-published tables.
   - **Edge Functions (`supabase/functions/`):** `health` and `send-push-notification` (`v6`, `ACTIVE`, `verify_jwt: false`, protected by `x-webhook-secret`).

---

## 2. External Services Status
- **MSG91 Phone OTP:** **NOT IMPLEMENTED.** `[auth.hook.send_sms]` is commented out in `supabase/config.toml`; no `send-sms-msg91` Edge Function or `send_sms_msg91` SQL hook exists; remote `auth.sms.enable_signup` is `false` (`Unsupported phone provider` on live APK login).
- **Razorpay:** **PARTIALLY IMPLEMENTED (DB RPCs only).** PostgreSQL schema (`payments`, `payment_transactions`, `payment_webhook_events`) and `service_role` RPCs (`register_razorpay_order`, `paise_to_rupees`, `process_razorpay_payment_event`) exist, **but zero Razorpay Edge Functions (`create-razorpay-order`, `razorpay-webhook`) exist**, Flutter online checkout is blocked in live mode, and Flutter `PaymentNotifier` is mock-only.
- **Firebase Cloud Messaging (FCM):** **IMPLEMENTED — NOT RUNTIME VERIFIED ON DEVICE.** `send-push-notification` Edge Function, FCM secrets, native webhook `send_push_on_notification_insert` (`HTTP 200` verified), and Flutter `FcmService` exist. Live Android device token registration & push delivery are `NOT TESTED` (`0` rows in `public.device_tokens`, blocked on Phone Auth / Test OTP login).

---

## 3. Current Approved Business Rules vs. Removed Scope
- **Retailer Verification / Approval:** **REMOVED.** Newly registered retailers receive `'APPROVED'` immediately (`20261203000100`). Admin retains `SUSPENDED` / `BLOCKED` / `DEACTIVATED` controls.
- **Credit Management:** **REMOVED FROM SCOPE.** Zero credit tables, columns, or runtime logic exist.
- **GST Billing:** **REMOVED FROM SCOPE.** Strictly non-GST commercial invoices (`is_gst_exempt = TRUE`, `strict_non_gst_compliance = TRUE`).
- **Google Sign-In:** **REMOVED FROM SCOPE.** Zero Google OAuth flows remain.
- **Stock Management:** **ADVISORY ONLY.** `products.stock_in_crates` is never checked or decremented by `place_retailer_order`. Availability is controlled via `products.is_active`, `products.is_available`, and `categories.is_visible`.
- **Ordering Windows:** **CURRENT / ENFORCED.** Evaluated server-side in `is_ordering_window_open()` (`Asia/Kolkata`, exceptions + `weekly_days` per-day hours) and enforced inside `place_retailer_order()`.
- **One Pending-Payment Rule (Rule 4.4):** **CURRENT / ENFORCED.** `place_retailer_order()` blocks new orders if any non-cancelled order has `payment_status IN ('PENDING', 'PARTIALLY_PAID')`.

---

## 4. Historical vs. Authoritative Note
Legacy workspace documents (`AGENTS.md`, `FRONTEND_COMPLETION_REPORT.md`, `PHASE_4_FINAL_COMPLETION_REPORT.md`, `SHARED_DOCUMENTATION/`) describe earlier mock-only or pre-v2.0 stages and must not be treated as proof of live backend integration.
