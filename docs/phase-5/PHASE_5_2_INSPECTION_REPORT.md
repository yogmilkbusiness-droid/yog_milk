# YOG MILK — Phase 5.2 Inspection Report (`PHASE_5_2_INSPECTION_REPORT.md`)
*Pre-Implementation Read-Only Inspection of `supabase/migrations/` (`000100`–`000800`)*
*Date: 1 December 2026*

---

## 1. Existing Implementation & Confirmed Issues

| ID | Area | File & Object | Confirmed Issue | Proposed Correction |
|---|---|---|---|---|
| **F1** | Document Verification Auth | `000800`: `protect_retailer_document_verification()`, `000400`: `retailer_documents_update_admin` | Trigger & RLS allow `is_admin_staff()` (any staff role), whereas `admin_verify_retailer_document()` restricts to `SUPER_ADMIN` and `ACCOUNTS_EXECUTIVE`. | Align trigger + `retailer_documents_update_admin` RLS policy to `has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE'])` (or `service_role`). |
| **F2** | Razorpay RPC Privileges | `000800`: `process_razorpay_payment_event()` | Revoked from `PUBLIC`, `anon`, `authenticated`, but lacks `GRANT EXECUTE ... TO service_role` and relies only on `current_setting('role', true)`. | `GRANT EXECUTE ... TO service_role` + helper `is_service_role_context()` checking both `current_setting('role', true) = 'service_role'` and JWT role claim. |
| **F3** | Razorpay Webhook Validation | `000800`: `process_razorpay_payment_event()` | Missing currency check (`INR`), event-type allowlist, positive amount check, `provider_order_id` binding/mismatch check, overpayment check, and cancelled/already-paid order check. | Add `register_razorpay_order()` (`service_role` only), add `p_currency TEXT DEFAULT 'INR'`, validate event type, currency, positive amount <= remaining balance, `provider_order_id` match, and idempotent `provider_payment_id` handling. |
| **F4** | FCM Device Token Ownership | `000800`: `register_device_token()` | `ON CONFLICT (fcm_token) DO UPDATE SET user_id = auth.uid()` allows cross-user token takeover. | Check existing owner `FOR UPDATE`; reject cross-user takeover; add `rotate_device_token(p_old_token, p_new_token, p_platform)` for safe atomic rotation. |
| **F5** | Delivery Prerequisites | `000300`: `assign_delivery_driver()`, `000800`: `update_delivery_status()` | `assign_delivery_driver()` allows assignment before `READY_FOR_DELIVERY` and resets `delivery_status` to `ASSIGNED` if reassigned while active; `update_delivery_status()` lacks `READY_FOR_DELIVERY` prerequisite check. | Enforce `order_status IN ('READY_FOR_DELIVERY', 'OUT_FOR_DELIVERY', 'DELIVERY_FAILED')` in both RPCs; preserve active `delivery_status` on driver reassignment; maintain `orders -> deliveries` lock order. |
| **F6** | Notification Read Scope | `000800`: `mark_all_notifications_read()` | Updates only `recipient_user_id = auth.uid()`, missing `recipient_role = 'ADMIN' AND recipient_user_id IS NULL` for admin staff. | Allow admin staff to mark `ADMIN`-role notifications read; keep retailer `RETAILER` global broadcast rows (`recipient_user_id IS NULL`) untouched by single-retailer bulk updates. |
| **F7** | Refund & Cancellation Consistency | `000300`: `record_payment_refund()`, `000800`: `cancel_order_atomic()` | `payment_transactions` lacks a unique index on refund `receipt_number`; `cancel_order_atomic()` should compute `refundable_amount` explicitly from net settled transactions. | Add `uq_payment_tx_refund_ref` partial unique index and compute `v_net_paid` directly from `payment_transactions` in `cancel_order_atomic()`. |
| **F8** | `pgcrypto` Extension Dependency | `000800`: `sha256_hex()` | Resolves `digest(bytea, text)` without verifying membership in the `pgcrypto` extension via `pg_depend`/`pg_extension`. | Join `pg_depend` (`deptype = 'e'`) + `pg_extension` (`extname = 'pgcrypto'`) inside migration `000900`. |
| **F9** | `business_settings` Placeholder Check | `000800`: `UPDATE business_settings` | Conditional `WHERE fssai_license_number = '11524022000189'` skips rows if a DB has other sample values. | Neutralize any remaining sample defaults (`PVT. LTD.`, `Devlali`, `+91 98201 54321`, `care@yogmilk.in`) to `PENDING_CONFIGURATION` and neutral non-GST memo text. |

---

## 2. Dependencies & Migration Safety
- **Forward-only migration:** `supabase/migrations/20261201000900_phase_5_2_hardening.sql` preserves `000100`–`000800` intact.
- **Frontend compatibility:** `process_razorpay_payment_event` adds `p_currency TEXT DEFAULT 'INR'` at the end so 8-argument calls remain compatible. All other existing RPC names and parameter lists are preserved.
- **Migration risks:** Low — all changes use `CREATE OR REPLACE FUNCTION`, `DROP POLICY IF EXISTS` + `CREATE POLICY`, and additive `CREATE UNIQUE INDEX IF NOT EXISTS`.
