# YOG MILK — Phase 5.2 Security Audit (`PHASE_5_2_SECURITY_AUDIT.md`)
*Date: 1 December 2026*

---

## 1. Security Hardening Applied in Phase 5.2

| Control | Before Phase 5.2 | After Phase 5.2 |
|---|---|---|
| Document Verification | Any `is_admin_staff()` could bypass trigger/RLS | Strictly `SUPER_ADMIN` & `ACCOUNTS_EXECUTIVE` (plus `service_role`) |
| Razorpay Webhook RPC | No `GRANT EXECUTE TO service_role`; relied only on `current_setting('role')` | Explicit `GRANT EXECUTE TO service_role`; `is_service_role_context()` checks DB role + JWT claim; `REVOKE ALL` from `PUBLIC`, `anon`, `authenticated` |
| Razorpay Payload Trust | Accepted any currency/event/amount without `provider_order_id` binding | Validates `INR`, supported events, `amount > 0 <= remaining`, `provider_order_id` match, dual idempotency |
| FCM Device Tokens | `ON CONFLICT DO UPDATE` overwrote `user_id` (cross-user takeover) | Rejects cross-user takeover (`FOR UPDATE`); safe `rotate_device_token()` |
| `pgcrypto` Resolution | Looked up `digest` without `pg_extension` check | Verified via `pg_depend` (`deptype = 'e'`) + `pg_extension` (`extname = 'pgcrypto'`) |

---

## 2. Remaining Integration & Security Tasks
1. **Razorpay Edge Function:** Implement HMAC-SHA256 webhook signature verification (`X-Razorpay-Signature`) in a Supabase Edge Function before calling `process_razorpay_payment_event()`.
2. **FCM Edge Function:** Implement server-side FCM HTTP v1 dispatch using `device_tokens` and server-only Firebase credentials.
3. **MSG91 SMS Hook:** Wire Supabase Auth Send SMS Hook to MSG91 API using server-side secrets.
4. **Runtime & Concurrency Verification:** Execute `01_database_verification_suite.sql` and `02_concurrency_two_session_tests.md` on a linked dev Supabase/PostgreSQL instance.
