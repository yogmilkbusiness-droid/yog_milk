# YOG MILK — Phase 5.2 Implementation Report (`PHASE_5_2_IMPLEMENTATION_REPORT.md`)
*Date: 1 December 2026 | Migration: `20261201000900_phase_5_2_hardening.sql`*

---

## 1. Summary of Phase 5.2 Corrections

1. **Document Verification Authorization (Fix 1):** Aligned `protect_retailer_document_verification()` and `retailer_documents_update_admin` RLS policy strictly to `SUPER_ADMIN` and `ACCOUNTS_EXECUTIVE` (plus `service_role`), matching `admin_verify_retailer_document()`.
2. **Razorpay RPC Privileges & Validation (Fixes 2 & 3):** Granted `EXECUTE` on `process_razorpay_payment_event()` and `register_razorpay_order()` exclusively to `service_role`; added `is_service_role_context()` checking both `current_setting('role', true)` and JWT claims; added currency (`INR`), event-type, positive-amount, `provider_order_id` binding, overpayment, and dual `event_id` + `provider_payment_id` idempotency checks.
3. **FCM Device Token Ownership (Fix 4):** Removed cross-user `ON CONFLICT ... DO UPDATE SET user_id = auth.uid()` takeover risk in `register_device_token()`; added `rotate_device_token()` for safe rotation.
4. **Delivery Prerequisites & Reassignment (Fix 5):** Enforced `order_status IN ('READY_FOR_DELIVERY', 'OUT_FOR_DELIVERY', 'DELIVERY_FAILED')` in both `assign_delivery_driver()` and `update_delivery_status()`, preserved active `delivery_status` on reassignment, and maintained `orders -> deliveries` lock order.
5. **Admin Role Notifications (Fix 6):** Updated `mark_all_notifications_read()` so admin staff can mark `ADMIN`-role notifications read while keeping single-retailer bulk updates scoped to `recipient_user_id = auth.uid()`.
6. **Refund & Cancellation Consistency (Fix 7):** Added `uq_payment_tx_refund_ref` unique index on refund references and computed `v_net_paid` directly from immutable `payment_transactions` in `cancel_order_atomic()`.
7. **`pgcrypto` Extension Dependency (Fix 8):** Resolved `digest(bytea, text)` strictly via `pg_depend` + `pg_extension` (`extname = 'pgcrypto'`).
8. **`business_settings` Neutralization (Fix 9):** Neutralized any remaining sample defaults to `PENDING_CONFIGURATION` and neutral non-GST memo wording.

---

## 2. Verified Database Totals (Post Phase 5.2)
- **Migrations:** 9 (`20261130000100` – `20261201000900`)
- **Enums:** 13 | **Tables:** 24 (24/24 RLS) | **Unique Policies:** 46 | **Unique Functions:** 35 | **Triggers:** 23 | **Views:** 4
- **Credit / GST Columns:** 0 | **`DATABASE/schema.sql`:** 0 bytes
