# YOG MILK — Phase 5.2.2 Concurrency Verification Report (`CONCURRENCY_VERIFICATION_REPORT.md`)
*Date: 1 December 2026 | Source: `supabase/tests/02_concurrency_two_session_tests.md`*

---

## 1. Execution Status: **BLOCKED**

Two independent PostgreSQL sessions (`psql` Session A and Session B) could not be executed because **`psql`**, **`supabase`**, and **`docker`** are **not installed** on this Windows host. Per validation rules, sequential SQL was **not** substituted as concurrency evidence.

---

## 2. Concurrency Scenarios Pending Execution

| # | Scenario | Session A Operation | Session B Operation | Expected Outcome | Status |
|---|---|---|---|---|---|
| 1 | Simultaneous Duplicate Razorpay Webhook | `process_razorpay_payment_event('evt_c1', ...)` | Identical `process_razorpay_payment_event('evt_c1', ...)` | One commits `PAID`; other skips idempotently (`duplicate_event_id`) | **BLOCKED** |
| 2 | Concurrent `FAILED` & `CAPTURED` for Same Payment ID | `payment.failed` (`pay_2`) | `payment.captured` (`pay_2`) | Serialized on `orders FOR UPDATE`: either `FAILED -> PAID` upgrade (1 row) or `PAID` rejects `FAILED` downgrade | **BLOCKED** |
| 3 | Two Different Payment IDs on Same Order | `payment.captured` (`pay_3a`) | `payment.captured` (`pay_3b`) | First settles `PAID`; second fails (`no remaining payable balance`) | **BLOCKED** |
| 4 | Concurrent Refund Requests | `record_payment_refund(..., 700.00, 'REF-1')` | `record_payment_refund(..., 700.00, 'REF-2')` | First succeeds (`net = 350.00`); second fails (`Invalid refund amount`) | **BLOCKED** |
| 5 | Two Admins Updating Same Delivery | `update_delivery_status(..., 'PICKED_UP')` | `update_delivery_status(..., 'PICKED_UP')` | First succeeds; second fails (`already in status PICKED_UP`) | **BLOCKED** |
| 6 | Cancellation & Payment Capture Simultaneously | `cancel_order_atomic(...)` | `process_razorpay_payment_event(..., TRUE)` | Serialized on `orders FOR UPDATE`: either cancelled rejects capture, or paid capture is retained as `refundable_amount` | **BLOCKED** |
