# YOG MILK — FCM Push Notification Plan (`FCM_NOTIFICATION_PLAN.md`)
*Date: 1 December 2026*

---

## 1. Database Readiness (Already Implemented)
- Table: `public.device_tokens` (`user_id`, `fcm_token`, `platform`, `is_active`, `last_seen_at`).
- RPCs: `register_device_token()`, `rotate_device_token()`, `deactivate_device_token()` (with cross-user takeover protection).
- In-app inbox: `public.notifications` (trilingual `title_en/hi/mr`, `body_en/hi/mr`) + `mark_notification_read()`, `mark_all_notifications_read()`.

## 2. Integration Steps
1. **Firebase Setup:** Add Android `google-services.json` to `yog_milk_retailer/android/app/` and `firebase_core` + `firebase_messaging` to `pubspec.yaml` (never store Firebase service-account JSON in Flutter!).
2. **Token Lifecycle (Flutter):**
   - After OTP login: call `register_device_token(token, 'ANDROID')`.
   - On `FirebaseMessaging.instance.onTokenRefresh`: call `rotate_device_token(oldToken, newToken, 'ANDROID')`.
   - On `signOut()`: call `deactivate_device_token(currentToken)`.
3. **Server Dispatch (`send-push-notification` Edge Function):**
   - Triggered on `INSERT` into `public.notifications` (via Supabase Database Webhook).
   - Looks up user's `preferred_language` (`en`/`hi`/`mr`) from `profiles`, selects localized title/body, dispatches via FCM HTTP v1, and marks `UNREGISTERED` tokens `is_active = FALSE`.
4. **In-App Sync:** Flutter `NotificationsScreen` & Home badge subscribe to `public.notifications` via Supabase Realtime.
