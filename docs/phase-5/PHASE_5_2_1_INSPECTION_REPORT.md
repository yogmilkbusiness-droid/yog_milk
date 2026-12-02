# YOG MILK — Phase 5.2.1 Inspection Report (`PHASE_5_2_1_INSPECTION_REPORT.md`)
*Pre-Implementation Inspection of `20261201000900_phase_5_2_hardening.sql` & Verification Suite*
*Date: 1 December 2026*

---

## 1. Migration History Check
Latest migration on disk is `20261201000900_phase_5_2_hardening.sql`. The next valid chronological filename is **`20261201001000_phase_5_2_1_corrective_hardening.sql`**.

---

## 2. Confirmed Findings

| ID | Area | File & Object | Confirmed Finding | Proposed Correction |
|---|---|---|---|---|
| **F1** | Razorpay Event/Success Consistency | `000900`: `process_razorpay_payment_event()` | `p_event_type` and `p_success` are validated independently, allowing `payment.failed` + `TRUE` or `payment.captured` + `FALSE`. | Enforce `payment.captured` → `p_success = TRUE`; `payment.failed` → `p_success = FALSE`; `order.paid` → `p_success = TRUE` with valid `p_provider_payment_id`. |
| **F2** | Razorpay Exact Amount & Paise Safety | `000900`: `process_razorpay_payment_event()` | Checks only `p_amount <= v_remaining`, permitting unexpected underpayment on online orders. | Enforce exact `p_amount = v_remaining` (2-decimal `NUMERIC(10,2)` precision) + add `public.paise_to_rupees(BIGINT)` helper. |
| **F3** | Pre-Registered `provider_order_id` | `000900`: `process_razorpay_payment_event()`, `register_razorpay_order()` | Webhook RPC allows `v_payment.provider_order_id IS NULL` and binds it on the fly; `payments.provider_order_id` lacks a unique index. | Reject `NULL` `v_payment.provider_order_id` in webhook RPC; add `uq_payments_provider_order_id` unique index; harden `register_razorpay_order()` against reassignment/ineligible orders. |
| **F4** | Global `provider_payment_id` Idempotency | `000200`: `uq_payment_tx_provider_id`, `000900`: `process_razorpay_payment_event()` | Unique index only covers `tx_status = 'PAID'`, allowing duplicate `FAILED` rows; duplicate check only runs in success branch. | Replace with global unique index `uq_payment_tx_provider_payment_global` on `payment_transactions(provider_payment_id)` (`WHERE provider_payment_id IS NOT NULL`), and check conflicts/idempotency for both `PAID` and `FAILED`. |
| **F5** | Delivery Enum Verification | `000100`: `order_status`, `delivery_status` | Verified `DELIVERY_FAILED` legitimately exists in **both** `public.order_status` (line 56) and `public.delivery_status` (line 87). | Document dual-enum legitimacy; no invalid cast exists. Keep `orders -> deliveries` lock order intact. |
| **F6** | Notification Test Isolation | `01_database_verification_suite.sql` | Counts all unread `ADMIN` notifications globally instead of isolated fixtures. | Use dedicated `v_notif_admin`, `v_notif_a`, `v_notif_b`, `v_notif_other` fixtures and verify exact `updated_count` and per-ID `is_read`. |
| **F7** | `SECURITY DEFINER` `search_path` Test | `01_database_verification_suite.sql` | Checks literal `cfg = 'search_path='` only. | Check robustly using `cfg ~ '^search_path=\s*$|^search_path=""$'` and verify no non-empty `search_path` exists on app functions. |
