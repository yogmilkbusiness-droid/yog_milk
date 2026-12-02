# YOG MILK — Next Integration Milestone Checklist (`NEXT_INTEGRATION_CHECKLIST.md`)
*Remaining Backend Integration Components (Do Not Implement Until Runtime DB Verification Passes)*
*Date: 1 December 2026*

---

## 1. Razorpay Payment Gateway Integration
- [ ] **Razorpay Order Creation Edge Function (`create-razorpay-order`):**
  - Authenticates retailer (`auth.uid()`), reads authoritative `orders.total_payable - orders.amount_paid` from PostgreSQL, creates Razorpay order via Razorpay REST API (`amount` in integer paise, `currency: "INR"`), and calls `public.register_razorpay_order(p_order_id, p_provider_order_id)` using `service_role`.
  - **Secret isolation:** `RAZORPAY_KEY_SECRET` stays strictly in Supabase Edge Function secrets (never in Flutter or Next.js client bundles).
- [ ] **Razorpay Webhook Edge Function (`razorpay-webhook`):**
  - Verifies `X-Razorpay-Signature` via HMAC-SHA256 using `RAZORPAY_WEBHOOK_SECRET` before trusting payload.
  - Computes SHA-256 `p_payload_hash` of raw request body and calls `public.process_razorpay_payment_event(p_event_id, p_event_type, p_payload_hash, p_order_id, p_provider_order_id, p_provider_payment_id, p_amount_paise, p_success, p_currency)`.

## 2. Firebase Cloud Messaging (FCM) Push Notifications
- [ ] **FCM Dispatch Edge Function (`send-push-notification`):**
  - Reads active `fcm_token` rows from `public.device_tokens` for target `user_id` using `service_role`.
  - Uses server-only Firebase Service Account credentials (`FIREBASE_SERVICE_ACCOUNT_JSON`) to call FCM HTTP v1 API.
  - Marks invalid/unregistered tokens `is_active = FALSE`.

## 3. MSG91 Phone + OTP Authentication (ADR-012)
- [ ] **Supabase Auth Send SMS Hook (`send-sms-msg91`):**
  - Enable `[auth.hook.send_sms]` in `supabase/config.toml` / Supabase Dashboard.
  - Edge Function verifies hook signature and dispatches 6-digit OTP via MSG91 API using server-only `MSG91_AUTH_KEY` and `MSG91_TEMPLATE_ID`.

## 4. Business Settings & Production Environment Variables
- [ ] Populate `PENDING_CONFIGURATION` fields in `public.business_settings` (`id = 1`) with owner-verified legal entity name, FSSAI number, hub address, phone, and support email.
- [ ] Confirm business policy for automatic vs manual refunds on cancelled `PAID`/`PARTIALLY_PAID` orders.
- [ ] Configure production secrets (`SUPABASE_SERVICE_ROLE_KEY`, `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`, `MSG91_AUTH_KEY`, `FIREBASE_SERVICE_ACCOUNT_JSON`) strictly in server-side Supabase/Next.js secrets.
