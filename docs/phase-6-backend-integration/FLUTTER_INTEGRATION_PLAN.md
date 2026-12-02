# YOG MILK — Flutter Retailer App Integration Plan (`FLUTTER_INTEGRATION_PLAN.md`)
*Date: 1 December 2026 | Target: `yog_milk_retailer` (Zero UI Redesign)*

---

## 1. Architecture Strategy
Phase 4 already isolated all data access behind abstract repository contracts (`AuthRepository`, `RetailerRepository`, `CatalogRepository`, `AddressRepository`, `OrderRepository`, `PaymentRepository`, `InvoiceRepository`, `NotificationRepository`, `ScheduleRepository`). We will introduce `Supabase*Repository` implementations and switch Riverpod providers via an explicit environment flag (`USE_MOCK_DATA=false`), **preserving all 28+ existing screens, themes, and trilingual L10n**.

## 2. Package Additions (`pubspec.yaml`)
- `supabase_flutter` (Auth, PostgREST, Realtime, Storage)
- `razorpay_flutter` (Online checkout UI)
- `firebase_core` + `firebase_messaging` (FCM device tokens & push)

## 3. Repository Wiring Map

| Contract | Supabase Implementation |
|---|---|
| `AuthRepository` | `supabase.auth.signInWithOtp(phone: '+91...')`, `verifyOTP(...)`, `profiles` + `retailers` insert/lookup |
| `RetailerRepository` | `SELECT`/`UPDATE` `public.retailers` + Realtime watch on `approval_status` & `has_pending_payment_block` |
| `AddressRepository` | CRUD on `public.retailer_addresses` |
| `CatalogRepository` | `SELECT` `public.categories` (`is_visible = TRUE`) & `public.products` (`is_active = TRUE`) |
| `ScheduleRepository` | `is_ordering_window_open()` RPC + Realtime on `ordering_schedules` & `ordering_schedule_exceptions` |
| `OrderRepository` | `SELECT` `orders` + `order_items` + `order_status_history` + `deliveries` (driver name & phone only); `place_retailer_order()` & `cancel_order_atomic()` RPCs |
| `PaymentRepository` | `SELECT` `payments` + `payment_transactions`; Edge Function `create-razorpay-order` + `razorpay_flutter` + Realtime watch |
| `InvoiceRepository` | `SELECT` `invoices` + `invoice_items` + signed URL from private `invoices` bucket |
| `NotificationRepository` | `SELECT` `notifications` + Realtime + `mark_notification_read()` / `mark_all_notifications_read()` |
