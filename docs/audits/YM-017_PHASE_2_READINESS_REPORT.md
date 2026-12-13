# YM-017 — Phase 2 Readiness & Security Review Report

**Date:** 2026-12-03  
**Project:** YOG MILK (`yog-milk-development` / `vnojbpbldezaxiszzgpc`)  
**Scope:** Phase 2 (`P2-01` through `P2-04`) Readiness Review (prior to live OTP and physical-device FCM testing; excludes Razorpay / Phase 3).

---

## 1. Completed Implementation

- **`P2-01` (MSG91 Edge Function & Persistent Guard):**
  - Implemented and deployed `supabase/functions/send-sms-msg91/index.ts` (`--no-verify-jwt`, `ACTIVE` on `vnojbpbldezaxiszzgpc`).
  - Applied migration `supabase/migrations/20261203000400_sms_hook_rate_limit_and_dedup.sql` creating `public.sms_hook_dedup`, `public.sms_otp_rate_limits` (RLS enabled; `REVOKE ALL` from `PUBLIC, anon, authenticated`), and `public.check_and_record_sms_hook_dispatch(...)` (`SECURITY DEFINER`, `SET search_path = ''`, `service_role`-only).
- **`P2-04` (Vault-Backed Notification Webhook — Complete & Verified):**
  - Rotated `NOTIFICATION_WEBHOOK_SECRET` into Supabase Edge Function secrets and Supabase Vault (`vault.secrets` / `vault.decrypted_secrets`).
  - Applied `supabase/migrations/20261203000300_vault_backed_notification_webhook.sql` replacing the plaintext `supabase_functions.http_request` trigger with `public.dispatch_notification_push_webhook()` (`SECURITY DEFINER`, `SET search_path = ''`, `REVOKE ALL ... FROM PUBLIC, anon, authenticated`).

---

## 2. Security Findings & Hardening Applied

1. **In-Memory State Replaced (`P2-01`):** Initial `send-sms-msg91` draft used per-isolate `Map`s for `webhook-id` deduplication and per-phone rate limiting. Replaced with atomic PostgreSQL RPC `check_and_record_sms_hook_dispatch` using SHA-256 `phone_hash` (never storing raw phone numbers in rate-limit tables).
2. **MSG91 Timeout Added (`P2-01`):** Added `AbortSignal.timeout(8000)` on the MSG91 Flow API `fetch` call, returning HTTP `504` on timeout and `502` on provider/network error.
3. **Standard Webhooks & Replay Protection (`P2-01`):** Verifies `webhook-id`, `webhook-timestamp` (`±300s` window), and `webhook-signature` (`v1,<hmac_sha256_base64>`) against `SEND_SMS_HOOK_SECRET` using constant-time comparison.
4. **Log & Account Safety (`P2-01`):** Structured logs emit only `event`, `webhook_id`, `user_id`, `phone_last4`, and `provider_type` (never OTPs, full phone numbers, or API secrets). Existing `SUSPENDED` retailers are blocked (`403`) before OTP dispatch.
5. **Vault & Webhook Security (`P2-04`):**
   - `pg_trigger` (`send_push_on_notification_insert`) calls `dispatch_notification_push_webhook()` with **zero** plaintext secrets.
   - `information_schema.table_privileges` for `vault` schema shows **0** grants to `PUBLIC`, `anon`, or `authenticated`.
   - `send-push-notification` still requires `x-webhook-secret` (unauthenticated `POST` returns HTTP `401`).

---

## 3. Supabase Auth Hook & FCM Readiness

### A. Send SMS Hook Compatibility (`P2-01` / `P2-02`)
- **Payload & Substitution:** Parses `{ user: { id, phone }, sms: { otp } }` and substitutes `OTP` (configurable via `MSG91_OTP_VAR_NAME`) into MSG91 Flow API `recipients[0]`.
- **Retries & Response:** Duplicate `webhook-id` retries return HTTP `200 {}` idempotently without re-sending SMS; successful dispatch returns HTTP `200 {}`.
- **Flutter Readiness:** `SupabaseAuthRepository` (`yog_milk_retailer/lib/src/core/auth/supabase_auth_repository.dart`) already uses `signInWithOtp` / `verifyOTP(type: OtpType.sms)` and preserves immediate retailer eligibility (`approval_status = 'APPROVED'`) and `SUSPENDED` enforcement.

### B. FCM Readiness & Why `sent: 0` Occurred (`P2-03`)
- **Why `sent: 0`:** Direct query on `public.device_tokens` confirmed `total_tokens: 0` and `active_android_tokens: 0`. No physical Android device has completed an authenticated session yet to call `register_device_token()`.
- **Flutter Wiring Verified:** `lib/app.dart` initializes `FcmService`, attaches foreground (`onMessage` -> local banner + refresh), background (`onMessageOpenedApp`), and terminated (`getInitialMessage` + `consumePendingRoute`) handlers, and calls `syncTokenForAuthenticatedUser` once per authenticated user. `FcmService` handles `onTokenRefresh`, and `AuthNotifier.signOut()` calls `deactivateCurrentDeviceToken`.
- **Physical Android Testing Requirements (`P2-03`):**
  1. Sign in on a physical Android device with an authenticated retailer session and verify `device_tokens` row (`platform = 'ANDROID'`, `is_active = true`, matching `user_id`).
  2. Trigger Admin/DB notifications and verify delivery in **foreground**, **background**, and **terminated** app states.
  3. Verify `onTokenRefresh` / logout cleanup (`is_active = false`) and cross-retailer notification isolation.

---

## 4. Actual Test Results (Categorized)

- **Direct Database Queries (`npx supabase db query --remote --read-only`):**
  - `public.device_tokens`: `total_tokens: 0`, `active_android_tokens: 0`.
  - `vault` schema privileges for `PUBLIC`, `anon`, `authenticated`: `0` rows.
  - `pg_trigger` (`public.notifications`): `send_push_on_notification_insert` -> `dispatch_notification_push_webhook()` (zero plaintext secrets).
  - `pg_proc` (`dispatch_notification_push_webhook`): `proacl: {postgres=X/postgres}`, `prosecdef: true`, `proconfig: ["search_path=\"\""]`.
  - `pg_proc` (`check_and_record_sms_hook_dispatch`): `proacl: {postgres=X/postgres,service_role=X/postgres}`, `prosecdef: true`, `proconfig: ["search_path=\"\""]`.
- **Authenticated / Role-Scoped Database Tests (`npx supabase db query --remote --yes`, rolled back):**
  - `check_and_record_sms_hook_dispatch` as `authenticated`: denied (`ERROR: 42501: permission denied`).
  - `check_and_record_sms_hook_dispatch` as `service_role` (dedup): `first_call: {"allowed": true, "count": 1}`, `dup_call: {"allowed": false, "reason": "duplicate_webhook"}`.
  - `check_and_record_sms_hook_dispatch` as `service_role` (rate limit `max=2`): `r1: count 1 (allowed)`, `r2: count 2 (allowed)`, `r3: count 3 (allowed: false, reason: "rate_limited")`.
  - `P2-04` Vault webhook end-to-end (`INSERT INTO public.notifications`, cleaned up): `net._http_response` `status_code: 200`, `{"success":true,"notification_id":"b1111111-1111-1111-1111-111111111101","sent":0,"deactivated":0}`.
- **Live Edge Function HTTP Probes (`curl.exe`):**
  - `GET /functions/v1/send-sms-msg91` -> `405`
  - `POST /functions/v1/send-sms-msg91` (with `SEND_SMS_HOOK_SECRET` unset) -> `500`
  - `POST /functions/v1/send-push-notification` (missing `x-webhook-secret`) -> `401`

---

## 5. Pending Dashboard Configuration & Remaining Blockers

1. **Required Secrets (`Edge Functions -> Secrets`):**
   - `MSG91_AUTH_KEY`
   - `MSG91_OTP_TEMPLATE_ID` (and optional `MSG91_OTP_VAR_NAME`, `MSG91_SENDER_ID`)
   - `SEND_SMS_HOOK_SECRET` (`v1,whsec_...`)
2. **Pending Supabase Dashboard Configuration (`vnojbpbldezaxiszzgpc`):**
   - Enable **Authentication -> Providers -> Phone**.
   - Configure **Authentication -> Hooks -> Send SMS Hook** (HTTPS: `https://vnojbpbldezaxiszzgpc.supabase.co/functions/v1/send-sms-msg91`) with `SEND_SMS_HOOK_SECRET`.
3. **Remaining Live Verification Blockers:**
   - Live OTP SMS delivery & verification on an actual phone number (`P2-01`, `P2-02`).
   - Physical Android `device_tokens` registration and foreground/background/terminated FCM delivery (`P2-03`).
