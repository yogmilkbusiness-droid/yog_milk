# YM-016 — Complete Notifications Integration Report

**Date:** 2026-12-02  
**Milestone:** `YM-016` — Notifications Integration (In-App + Realtime + FCM Push + Admin Console)  
**Supabase Project:** `yog-milk-development` (`vnojbpbldezaxiszzgpc`)  
**Status:** **IMPLEMENTATION COMPLETE — LIVE DEVICE / WEBHOOK QA PENDING**

---

## 1. Initial Architecture & Database Objects Reused
- **Database Tables Reused (Zero New Tables / Migrations):**
  - `public.notifications` (`id`, `recipient_user_id`, `recipient_role`, `category`, `priority`, `event_type`, `title_en/hi/mr`, `body_en/hi/mr`, `reference_id`, `action_route`, `is_read`, `read_at`, `created_at`) — already published in `supabase_realtime`.
  - `public.device_tokens` (`id`, `user_id`, `fcm_token`, `platform`, `is_active`, `last_seen_at`) + `register_device_token(p_fcm_token, p_platform)` and `deactivate_device_token(p_fcm_token)` RPCs.
- **RLS Policies Reused:** `notifications_select_scoped`, `notifications_update_read_own`, `notifications_insert_admin`, `device_tokens_own_all`.
- **Existing Event Triggers / RPCs Mapped (No Duplicate Inserts):**
  - **Orders:** `place_retailer_order`, `admin_advance_order_status`, `cancel_order_atomic` -> `ORDERS` notifications.
  - **Deliveries:** `assign_delivery_driver`, `update_delivery_status` -> `DELIVERIES` notifications.
  - **Payments:** `record_manual_payment`, `record_payment_refund`, `process_razorpay_payment_event` -> `PAYMENTS` notifications.
  - **Admin Broadcasts:** Admin `/notifications` inserts into `public.notifications` (`BROADCASTS` / `PAYMENTS`).

## 2. Firebase & Android Configuration
- Verified existing `yog_milk_retailer/android/app/google-services.json` (`project_id: yog-milk-development`, `package_name: com.yogmilk.retailer.yog_milk_retailer`).
- Added `com.google.gms.google-services` (`4.4.2`) in `android/settings.gradle.kts` and `android/app/build.gradle.kts`.
- Added `POST_NOTIFICATIONS` permission and `com.google.firebase.messaging.default_notification_channel_id = yog_milk_notifications` in `android/app/src/main/AndroidManifest.xml`.
- Added `firebase_core`, `firebase_messaging`, and `flutter_local_notifications` in `yog_milk_retailer/pubspec.yaml`.

## 3. Secure Server-Side FCM Edge Function (`send-push-notification`)
- Created and deployed `supabase/functions/send-push-notification/index.ts` (`--no-verify-jwt` for internal Database Webhook dispatch, protected by constant-time `x-webhook-secret` comparison against `NOTIFICATION_WEBHOOK_SECRET`).
- Configured Edge Function secrets on `vnojbpbldezaxiszzgpc`: `FCM_PROJECT_ID`, `FCM_CLIENT_EMAIL`, `FCM_PRIVATE_KEY`, `NOTIFICATION_WEBHOOK_SECRET`. (Zero credentials committed to Git or placed in frontend code.)
- Uses FCM HTTP v1 (`https://fcm.googleapis.com/v1/projects/${FCM_PROJECT_ID}/messages:send`) with WebCrypto RS256 OAuth2 JWT exchange, worker-level deduplication by `notification_id`, Android channel `yog_milk_notifications`, minimal safe data payload, and automatic deactivation (`is_active = false`) of `UNREGISTERED` / invalid device tokens.
- Verified unauthenticated `POST` returns `HTTP 401 {"error":"Unauthorized"}`.

## 4. Flutter & Admin Implementation
- **Flutter:**
  - `lib/src/core/notifications/supabase_notification_repository.dart`: live `notifications` queries, `markAsRead`, `markAsUnread`, `markAllAsRead`, `registerDeviceToken`, `deactivateDeviceToken`, Realtime `notifications` subscription, localized `en`/`hi`/`mr` mapping, and safe GoRouter deep-link resolution.
  - `lib/src/core/notifications/fcm_service.dart`: idempotent `Firebase.initializeApp()`, Android `yog_milk_notifications` channel, single-prompt Android 13+ permission handling (`SharedPreferences`), token registration/refresh, single-device token deactivation on logout (`auth_controller.dart`), foreground banner + inbox refresh, background/terminated tap routing (`app.dart`).
  - `lib/src/core/mock_engine/notification_controller.dart` & `lib/src/features/notifications/notifications_screen.dart`: `RefreshIndicator`, loading skeleton, empty state, error/auth retry state, `Load More` pagination, and Realtime sync.
- **Admin Dashboard:**
  - `yog_milk_admin/lib/repositories/notifications-repository.ts`, `lib/services/notifications-service.ts`, and `app/(dashboard)/notifications/page.tsx`: live `public.notifications` feed, category/unread/search filters, mark read / mark all read, RBAC-gated (`SUPER_ADMIN`, `DISPATCH_COORDINATOR`) Announcement Composer (`ALL_RETAILERS`, `PENDING_PAYMENT_ONLY`, `SPECIFIC_RETAILER`), and Realtime sync.

## 5. Verification & Remaining Steps
- **Admin:** `npx tsx --test tests/notifications.test.ts tests/invoices.test.ts` (**5/5 passed**), `npm run typecheck` (`exit 0`), `npm run lint` (`exit 0`), `npm run build` (`exit 0`, 18/18 routes).
- **Edge Function:** Deployed `send-push-notification`; unauthenticated POST rejected with `HTTP 401`.
- **Flutter:** `flutter analyze` (`No issues found!`, `exit 0`), `flutter test` (`117/117` passed, `exit 0`), and `flutter build apk --debug --no-pub` (`build\app\outputs\flutter-apk\app-debug.apk` built, `exit 0` after enabling `isCoreLibraryDesugaringEnabled = true` and `desugar_jdk_libs:2.1.4` in `android/app/build.gradle.kts`).
- **Remaining Manual / Physical-Device Setup:**
  1. In **Supabase Dashboard -> Database -> Webhooks**, bind `public.notifications` (`INSERT` event) to `https://vnojbpbldezaxiszzgpc.supabase.co/functions/v1/send-push-notification` with header `x-webhook-secret: <NOTIFICATION_WEBHOOK_SECRET>` (one authoritative trigger path).
  2. Test foreground, background, terminated push delivery, and multi-retailer account switching on a physical Android device once test OTP login (`YM-018` / Dashboard Test Phone) is active.
