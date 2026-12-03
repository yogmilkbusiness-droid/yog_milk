# YM-016 — Notifications Integration Final Verification Report

**Date:** 2026-12-02  
**Milestone:** `YM-016` — Complete Notifications Integration (Supabase + Database Webhook + Edge Function + FCM HTTP v1 + Flutter + Admin)  
**Target Environment:** `yog-milk-development` (`vnojbpbldezaxiszzgpc`) — Development Only  
**Overall Status:** **LIVE DATABASE-TO-EDGE-FUNCTION PIPELINE VERIFIED (`HTTP 200`) — PHYSICAL ANDROID DEVICE FCM PUSH PENDING (`0` REGISTERED DEVICE TOKENS)**

---

## 1. Initial Implementation Status
- **PASS** — Core `YM-016` code was already implemented and verified:
  - Edge Function `supabase/functions/send-push-notification/index.ts` deployed (`v2`, `ACTIVE`, `verify_jwt: false`).
  - Flutter FCM integration (`FcmService`, `SupabaseNotificationRepository`, `NotificationNotifier`, `NotificationsScreen`, `app.dart`, `auth_controller.dart`, `AndroidManifest.xml`, `build.gradle.kts` with core library desugaring).
  - Admin `/notifications` (`NotificationsService`, `SupabaseNotificationsRepository`, `app/(dashboard)/notifications/page.tsx`).

---

## 2. Supabase Inspection Results
- **PASS** — **CLI & Project Linkage:** Supabase CLI `3.5.0` linked to `yog-milk-development` (`vnojbpbldezaxiszzgpc`), `ACTIVE_HEALTHY`, PostgreSQL `17.12.0.002`.
- **PASS** — **Edge Function & Secrets:** `send-push-notification` is `ACTIVE` (`v2`, `verify_jwt: false`). Secrets configured: `FCM_PROJECT_ID`, `FCM_CLIENT_EMAIL`, `FCM_PRIVATE_KEY`, `NOTIFICATION_WEBHOOK_SECRET`.
- **PASS** — **RLS Policies:** Verified `notifications_select_scoped`, `notifications_insert_admin`, `notifications_update_read_own`, and `device_tokens_own_all` on `public.notifications` and `public.device_tokens`.
- **PASS** — **Existing Triggers & Extensions:** `public.notifications` has `trg_protect_notification_columns` (`BEFORE UPDATE`). Zero duplicate `http_request` triggers exist. `pg_net` (`0.20.4`) is available (`installed_version: null`), and `supabase_functions` schema does not exist yet.
- **PASS** — **QA Fixtures & Device Tokens:** `CONC Shop 1` (`user_id: f1111111-1111-1111-1111-111111111101`) is available; `public.device_tokens` currently has `0` rows.

---

## 3. Secret Management Results
- **PASS** — **Recovery Check:** Checked process/user/machine environment variables, `.env*` files (`yog_milk_admin/.env.example`, `yog_milk_admin/.env.local`, `yog_milk_retailer/.env.example`), and `vault.secrets` (`null`). Existing `NOTIFICATION_WEBHOOK_SECRET` plaintext is write-only and unrecoverable.
- **PASS** — **Automated Secret Rotation:** Generated a fresh 32-byte cryptographically random secret in-memory (never printed, logged, or committed to Git) and updated `NOTIFICATION_WEBHOOK_SECRET` on `vnojbpbldezaxiszzgpc` via `npx supabase secrets set --remote=vnojbpbldezaxiszzgpc --yes`. Verified updated timestamp (`2026-12-02T17:41:43.183Z`) and digest via `npx supabase secrets list`.
- **PASS** — **Other Secrets Untouched:** `FCM_PROJECT_ID`, `FCM_CLIENT_EMAIL`, `FCM_PRIVATE_KEY`, and all `SUPABASE_*` secrets were left untouched.

---

## 4. Database Webhook Creation Status
- **PASS** — **Native Database Webhook (`send_push_on_notification_insert`):**
  - Enabled (`tgenabled = 'O'`, `AFTER INSERT ON public.notifications`), `pg_net` and `supabase_functions` active.
  - Verified trigger arguments: `header_keys = ["Content-type", "x-webhook-secret"]` and `param_keys = null` (`x-webhook-secret` is configured as an HTTP Header, not an HTTP Parameter).

---

## 5. Edge Function Deployment & Verification Status
- **PASS** — `POST` without `x-webhook-secret` -> `HTTP 401` `{"error":"Unauthorized"}`.
- **PASS** — `POST` with invalid `x-webhook-secret` -> `HTTP 401` `{"error":"Unauthorized"}`.
- **PASS** — `GET` request -> `HTTP 405` `{"error":"Method not allowed"}`.
- **PASS** — Valid `x-webhook-secret` + valid Supabase webhook payload (`record.id` = non-existent UUID) -> `HTTP 404` `{"error":"Notification record not found"}` (confirmed secret validation, `record.id` extraction, and read-only PostgREST lookup in Edge Function logs).
- **PASS** — Valid `x-webhook-secret` + missing `notification_id` (`{}`) -> `HTTP 400` `{"error":"notification_id is required"}`.
- **PASS** — Valid `x-webhook-secret` + invalid JSON -> `HTTP 400` `{"error":"Invalid JSON payload"}`.
- **PASS (Code Inspection)** — Direct `notification_id` support, 60s worker-level deduplication (`isDuplicateDispatch`), FCM OAuth2 RS256 error handling (`502`), FCM delivery failure handling (`failedCount`), `UNREGISTERED` token deactivation, and non-destructive `public.notifications` reads verified in `supabase/functions/send-push-notification/index.ts`.
- **PASS** — Edge Function logs (`npx supabase logs --remote`) show clean boot (`27–31ms`) and zero unhandled runtime errors.

---

## 6. Database-to-Edge-Function Test Results
- **PASS (Controlled DB Insert -> Webhook Invocation -> `HTTP 200`):** Inserted controlled QA notification (`id: a014193f-cbcd-412b-a5fb-4fe00ac702ed`, `event_type: QA_FINAL_WEBHOOK_CHECK`) for QA fixture `CONC Shop 1` (`f1111111-1111-1111-1111-111111111101`).
- **PASS (`pg_net` Response):** `net._http_response` (`id: 2`, `2026-12-02 18:11:27.997381+00`) recorded `status_code = 200`, `error_msg = null`, `content = {"success":true,"notification_id":"a014193f-cbcd-412b-a5fb-4fe00ac702ed","sent":0,"deactivated":0}`.
- **PASS (Webhook Auth & Notification ID Extraction):** Edge Function logs confirmed `function-edge POST | 200` (with no secret in URL) and PostgREST `GET | 200` on `public.notifications` (`id=eq.a014193f-cbcd-412b-a5fb-4fe00ac702ed`) and `public.device_tokens` (`user_id=in.(f1111111-1111-1111-1111-111111111101)`).
- **PASS (In-App Notification Intact):** Confirmed `a014193f-cbcd-412b-a5fb-4fe00ac702ed` remains intact in `public.notifications` (`is_read = false`).
- **NOT TESTED (Live Duplicate HTTP Replay) / PASS (Code Inspection):** A second authenticated HTTP replay for `a014193f-cbcd-412b-a5fb-4fe00ac702ed` could not be sent directly without the user's rotated secret or creating a duplicate notification; worker-level deduplication (`isDuplicateDispatch`) is verified in `send-push-notification/index.ts`.

---

## 7. FCM Dispatch & Device Token Registration Results
- **PASS (Schema & RPC Inspection):** Inspected `public.device_tokens` (`id`, `user_id`, `fcm_token`, `platform`, `is_active`, `last_seen_at`, `created_at`, `updated_at`) and `register_device_token(p_fcm_token, p_platform)` (enforces `auth.uid()`, non-empty token, ownership check, upserts `platform`, `is_active = TRUE`, `last_seen_at`).
- **FAIL -> FIXED (Previous Debug APK Missing Supabase `--dart-define`s + Init Race):**
  - `public.device_tokens` had `0` rows and `supabase logs` had `0` mobile auth/`register_device_token` calls because the prior debug APK was built without `--dart-define=SUPABASE_URL` / `--dart-define=SUPABASE_ANON_KEY` (`SupabaseConfig.isConfigured == false`, falling back to offline mock mode).
  - Also fixed a startup race in `FcmService.syncTokenForAuthenticatedUser()` (`await (_initFuture ?? initialize())` before checking `_firebaseAvailable`).
  - Rebuilt `yog_milk_retailer\build\app\outputs\flutter-apk\app-debug.apk` with live `SUPABASE_URL` & `SUPABASE_ANON_KEY` (`flutter analyze`: 0 issues; APK built in `90.6s`, `exit 0`).
- **NOT TESTED (Live Physical Device Token & Push):** Pending installation of the newly rebuilt live-Supabase debug APK and QA sign-in on the physical Android device.
- **PASS (Code & Secret Readiness):** `FCM_PROJECT_ID`, `FCM_CLIENT_EMAIL`, and `FCM_PRIVATE_KEY` secrets are configured on `vnojbpbldezaxiszzgpc`; `send-push-notification` FCM HTTP v1 payload and `UNREGISTERED` token cleanup verified by inspection.

---

## 8. Flutter Validation Results
- **PASS (Static & Unit/Widget Verification)** — Verified `FcmService`, `SupabaseNotificationRepository`, `app.dart`, `auth_controller.dart`, `NotificationsScreen`, `AndroidManifest.xml` (`POST_NOTIFICATIONS`, `yog_milk_notifications`), and `build.gradle.kts` (`google-services` `4.4.2`, core library desugaring).
- **NOT TESTED (Physical Android Device)** — Foreground banner, background delivery, terminated-state tap navigation, live token registration, and multi-account token reassignment require a physical Android device + OTP login.

---

## 9. Security Test Results
- **PASS** — `git grep -n "BEGIN PRIVATE KEY"` (excluding docs and Edge Function PEM parser) returned 0 matches.
- **PASS** — No `NOTIFICATION_WEBHOOK_SECRET`, Firebase private key, or `service_role` key in Git, Flutter, or Admin frontend bundles.
- **PASS** — Unauthorized webhook requests strictly rejected (`401`).
- **PASS** — Zero duplicate webhooks or duplicate triggers created.
- **PASS** — Existing order, delivery, payment triggers and RLS policies untouched.

---

## 10. Build & Regression Test Results
- **PASS** — Flutter `flutter analyze`: `No issues found!` (`exit 0`)
- **PASS** — Flutter `flutter test`: `117/117` passed (`exit 0`)
- **PASS** — Flutter `flutter build apk --debug --no-pub`: `build\app\outputs\flutter-apk\app-debug.apk` built (`exit 0`)
- **PASS** — Admin `npx tsx --test tests/notifications.test.ts tests/invoices.test.ts`: `5/5` passed (`exit 0`)
- **PASS** — Admin `npm run typecheck`: passed (`exit 0`)
- **PASS** — Admin `npm run lint`: passed (`exit 0`; 2 pre-existing `<img>` warnings in `app/(dashboard)/catalog/page.tsx` and `components/features/catalog/ProductDetailModal.tsx`)
- **PASS** — Admin `npm run build`: passed (`exit 0`, 18/18 routes, `/notifications` = `8.93 kB`)

---

## 11. Remaining Manual Actions & Physical-Device Testing Status
- **Database Webhook Setup:** **COMPLETE (`HTTP 200` Verified).**
- **Physical-Device Testing:** **NOT TESTED / PENDING.** Install `yog_milk_retailer\build\app\outputs\flutter-apk\app-debug.apk` on a physical Android device, sign in with a QA retailer account so `public.device_tokens` receives an `ANDROID` token, and test foreground, background, terminated push delivery, and account sign-out/switching.
