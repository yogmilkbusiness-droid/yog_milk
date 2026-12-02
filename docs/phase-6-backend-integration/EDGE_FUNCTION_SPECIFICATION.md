# YOG MILK — Supabase Edge Function Specification (`EDGE_FUNCTION_SPECIFICATION.md`)
*Date: 1 December 2026*

---

## 1. Planned Directory Layout (`supabase/functions/`)
```text
supabase/functions/
  _shared/
    cors.ts          # Strict origin allowlist & preflight handler
    supabase.ts      # createUserClient(req) & createServiceClient() helpers
    responses.ts     # Standardized JSON { ok, data, error } & HTTP status codes
  create-razorpay-order/index.ts
  razorpay-webhook/index.ts
  send-push-notification/index.ts
  send-sms-msg91/index.ts   # Optional if MSG91 Send SMS Hook is chosen
```

## 2. Function Contracts

| Function | Caller / Auth | Required Secrets | DB RPC / Tables Used |
|---|---|---|---|
| `create-razorpay-order` | Flutter Retailer (Bearer JWT verified via `auth.getUser()`) | `SUPABASE_SERVICE_ROLE_KEY`, `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET` | Reads `orders` (`total_payable - amount_paid`), calls Razorpay `/v1/orders`, invokes `register_razorpay_order(p_order_id, p_provider_order_id)` |
| `razorpay-webhook` | Razorpay Servers (`X-Razorpay-Signature` HMAC-SHA256; `verify_jwt = false`) | `SUPABASE_SERVICE_ROLE_KEY`, `RAZORPAY_WEBHOOK_SECRET` | Invokes `process_razorpay_payment_event(p_event_id, p_event_type, p_payload_hash, p_order_id, p_provider_order_id, p_provider_payment_id, p_amount_paise, p_success, p_currency)` |
| `send-push-notification` | Internal DB Webhook / Admin Server (`service_role` or verified Admin JWT) | `SUPABASE_SERVICE_ROLE_KEY`, `FIREBASE_SERVICE_ACCOUNT_JSON` | Reads active `device_tokens`, sends FCM HTTP v1 message, deactivates invalid tokens |
| `send-sms-msg91` | Supabase Auth Send SMS Hook (Standard Webhooks signature verification) | `SEND_SMS_HOOK_SECRETS`, `MSG91_AUTH_KEY`, `MSG91_TEMPLATE_ID` | Dispatches 6-digit OTP via MSG91; Supabase Auth handles OTP storage/verification |

---

## 3. Admin Authentication and Initial Administrator Provisioning

### 3.1 Implementation Status
- **Implemented:** None (no Edge Functions exist yet; `public.write_audit_log(...)` exists in PostgreSQL).
- **Partially Implemented:** None in Edge Functions.
- **Not Implemented:** Optional admin invite & security audit Edge Functions / Next.js server handlers.

### 3.2 Edge Function vs. Next.js Server Route Responsibility
Because `yog_milk_admin` runs on Next.js App Router (`@supabase/ssr`), core login (`signInWithPassword`), session refresh, password change (`updateUser`), and password recovery (`resetPasswordForEmail`) use **Supabase Auth directly** without custom password-handling Edge Functions.

However, two privileged server-only operations must **never** run in browser code and may be implemented either as Next.js server-only Route Handlers (using `SUPABASE_SERVICE_ROLE_KEY` on the server) or Supabase Edge Functions:

| Endpoint / Function | Caller / Auth | Required Secrets | Responsibility & DB Interaction |
|---|---|---|---|
| `admin-invite-staff` *(or Next.js `/api/admin/staff/invite`)* | Authenticated `SUPER_ADMIN` only (verified via `auth.getUser()` + `user_roles.role = 'SUPER_ADMIN' AND is_active = TRUE`) | `SUPABASE_SERVICE_ROLE_KEY` | Invites subsequent admin staff via `supabase.auth.admin.inviteUserByEmail(...)`, upserts `public.profiles` & `public.user_roles`, and calls `public.write_audit_log(...)`. Not used for public signup. |
| `log-admin-auth-event` *(or Next.js `/api/auth/audit`)* | Admin Dashboard auth flow (or authenticated admin) | `SUPABASE_SERVICE_ROLE_KEY` | Calls internal `SECURITY DEFINER` `public.write_audit_log(...)` to record `ADMIN_LOGIN_SUCCESS`, `ADMIN_LOGIN_FAILED`, `ADMIN_ROLE_DENIED`, `ADMIN_PASSWORD_CHANGED`, and `ADMIN_PASSWORD_RESET_COMPLETED` without exposing `write_audit_log` to `authenticated` clients. |

> **Rule:** Never build custom password hashing, custom password-reset token tables, or plaintext password endpoints in Edge Functions. Delegate all credential verification and recovery tokens to Supabase Auth.
