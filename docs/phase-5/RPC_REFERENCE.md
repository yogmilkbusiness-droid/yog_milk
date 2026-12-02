# YOG MILK — Definitive RPC & Function Reference (`RPC_REFERENCE.md`)
*Exact SQL Signatures from `000300_functions_and_triggers.sql` & `000800_phase_5_1_hardening.sql`*
*Date: 1 December 2026 | Total Application Functions: 32 (All `SET search_path = ''`)*

---

## 1. User-Callable Transactional RPCs (`GRANT EXECUTE TO authenticated`)

1. **`public.is_ordering_window_open(p_check_at TIMESTAMPTZ DEFAULT pg_catalog.now()) → JSONB`**
   - *Auth:* `authenticated` | Evaluates `ordering_schedules` + `ordering_schedule_exceptions` in `Asia/Kolkata`.
2. **`public.place_retailer_order(p_items JSONB, p_payment_method public.payment_method, p_address_id UUID DEFAULT NULL, p_special_instructions TEXT DEFAULT NULL) → JSONB`**
   - *Auth:* `APPROVED` retailer | Authoritative DB pricing, `minimum_quantity`, `quantity_increment`, Rule 4.1 gate, Rule 4.4 (`PENDING`/`PARTIALLY_PAID`) block. `stock_in_crates` is advisory-only.
3. **`public.record_manual_payment(p_order_id UUID, p_amount NUMERIC, p_payment_method public.payment_method, p_receipt_number TEXT, p_notes TEXT DEFAULT NULL) → JSONB`**
   - *Auth:* `SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE` | Appends immutable `payment_transactions` row, prevents duplicate `receipt_number` & overpayment, recomputes cumulative `amount_paid`.
4. **`public.record_payment_refund(p_order_id UUID, p_refund_amount NUMERIC, p_reason TEXT, p_reference TEXT DEFAULT NULL) → JSONB`**
   - *Auth:* `SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE` | Appends `REFUND` transaction, validates `p_refund_amount <= amount_paid`.
5. **`public.assign_delivery_driver(p_order_id UUID, p_driver_name TEXT, p_driver_phone TEXT, p_common_van_info TEXT DEFAULT 'Yog Milk Delivery Van') → JSONB`**
   - *Auth:* `SUPER_ADMIN`, `DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR` | ADR-013 driver assignment + `delivery_status_history` + notification + audit.
6. **`public.update_delivery_status(p_delivery_id UUID, p_new_status public.delivery_status, p_failure_reason TEXT DEFAULT NULL, p_follow_up_action TEXT DEFAULT NULL, p_notes TEXT DEFAULT NULL) → JSONB`**
   - *Auth:* `SUPER_ADMIN`, `DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR` | Locks `orders` then `deliveries`, enforces strict transitions (`NOT_ASSIGNED → ASSIGNED → PICKED_UP → OUT_FOR_DELIVERY → DELIVERED`, plus `DELIVERY_FAILED`/`RETURNED`), syncs `orders.order_status` & `orders.delivery_status`.
7. **`public.admin_advance_order_status(p_order_id UUID, p_new_status public.order_status, p_notes TEXT DEFAULT NULL) → JSONB`**
   - *Auth:* `is_admin_staff()` | Preparation stages only (`PLACED → CONFIRMED → PROCESSING → READY_FOR_DELIVERY`). Dispatch/delivery milestones must use `update_delivery_status()`.
8. **`public.cancel_order_atomic(p_order_id UUID, p_reason TEXT) → JSONB`**
   - *Auth:* Order owner (`PLACED`/`CONFIRMED` & `NOT_ASSIGNED`) or `is_admin_staff()` | Locks `orders` then `deliveries`, writes `delivery_status_history` if delivery was assigned, retains settled `amount_paid` for refund settlement, returns `refundable_amount`.
9. **`public.admin_update_retailer_status(p_retailer_id UUID, p_status public.retailer_status, p_reason TEXT DEFAULT NULL) → JSONB`**
   - *Auth:* `SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE` | Updates `approval_status`, logs timeline, audit, and notification.
10. **`public.admin_verify_retailer_document(p_document_id UUID, p_status public.document_status, p_notes TEXT DEFAULT NULL) → JSONB`** *(Phase 5.1)*
    - *Auth:* `SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE` | Verifies or rejects `retailer_documents` with server-stamped `verified_at`/`verified_by`.
11. **`public.mark_notification_read(p_notification_id UUID) → JSONB`** & **`public.mark_all_notifications_read() → JSONB`** *(Phase 5.1)*
    - *Auth:* `authenticated` (owner only) | Updates `is_read` & `read_at` safely.
12. **`public.verify_audit_log_chain() → JSONB`** *(Phase 5.1)*
    - *Auth:* `SUPER_ADMIN` | Recomputes canonical SHA-256 chain from `GENESIS` across all `audit_logs`.
13. **`public.register_device_token(p_fcm_token TEXT, p_platform TEXT DEFAULT 'ANDROID') → JSONB`** & **`public.deactivate_device_token(p_fcm_token TEXT) → JSONB`** *(Phase 5.1)*
    - *Auth:* `authenticated` | Registers/rotates/deactivates FCM tokens in `device_tokens`.

---

## 2. Trusted Backend / Internal-Only Functions (`REVOKE ALL FROM PUBLIC, anon, authenticated`)

- `public.process_razorpay_payment_event(...)` *(service_role only — Razorpay webhook idempotency & settlement)*
- `public.write_audit_log(...)`, `public.sha256_hex(TEXT)`, `public.recompute_order_payment_totals(UUID)`
- `public.assign_retailer_account_code_on_insert()`, `public.generate_retailer_account_code()`, `public.generate_code(...)`
- `public.protect_retailer_privileged_columns()`, `public.protect_retailer_document_verification()`, `public.protect_notification_immutable_columns()`
- `public.sync_retailer_pending_payment_block()`, `public.prevent_append_only_mutation()`, `public.set_updated_at()`
- RLS helpers (`authenticated` execute for policy evaluation): `is_admin_staff()`, `has_admin_role()`, `current_retailer_id()`, `is_approved_retailer()`
