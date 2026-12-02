# YOG MILK — Phase 5.2.2 Dual-Session Concurrency Test Guide
*Genuine Independent-Session Locking Tests (`psql` Session A + Session B)*

Execute each scenario using **two separate `psql` sessions** against a development Supabase/PostgreSQL database. **Status:** NOT EXECUTED locally (`psql` and `docker` not installed).

---

## 1. Two Identical Razorpay Webhook Events Arriving Simultaneously
- **Session A:** `SELECT public.process_razorpay_payment_event('evt_c1', 'payment.captured', 'hash_1', '<ORDER_ID>', 'ord_1', 'pay_1', 105000, TRUE, 'INR');`
- **Session B (simultaneous):** Identical call.
- **Expected Locking:** Session B blocks on `orders FOR UPDATE` / `payment_webhook_events`.
- **Expected DB State:** 1 `payment_webhook_events` row, 1 `payment_transactions` row (`PAID`, `1050.00`), `orders.amount_paid = 1050.00`, `orders.payment_status = 'PAID'`, 1 `order_status_history` payment row.

## 2. Failed & Captured Events Arriving Simultaneously for Same Payment ID
- **Session A:** `...('evt_f', 'payment.failed', 'hash_f', '<ORDER_ID>', 'ord_1', 'pay_2', 105000, FALSE, 'INR');`
- **Session B (simultaneous):** `...('evt_c', 'payment.captured', 'hash_c', '<ORDER_ID>', 'ord_1', 'pay_2', 105000, TRUE, 'INR');`
- **Expected Locking:** Serialized on `orders FOR UPDATE`.
  - If A commits first: A inserts `FAILED`; B upgrades that exact row `FAILED -> PAID`.
  - If B commits first: B inserts `PAID`; A fails with `Cannot downgrade PAID transaction pay_2 to FAILED.`
- **Expected DB State:** 1 `payment_transactions` row (`PAID`), `orders.amount_paid = 1050.00`, `orders.payment_status = 'PAID'`.

## 3. Two Different Payment IDs Attempting to Settle Same Order
- **Session A:** `...('evt_3a', 'payment.captured', 'h3a', '<ORDER_ID>', 'ord_1', 'pay_3a', 105000, TRUE, 'INR');`
- **Session B:** `...('evt_3b', 'payment.captured', 'h3b', '<ORDER_ID>', 'ord_1', 'pay_3b', 105000, TRUE, 'INR');`
- **Expected:** First commits `PAID`; second blocks on `orders FOR UPDATE` and fails with `Order ... has no remaining payable balance.`
- **Expected DB State:** 1 `payment_transactions` row, `orders.amount_paid = 1050.00`.

## 4. Two Refund Requests Attempting to Refund Same Payment
- **Session A (order net paid `1050.00`):** `SELECT public.record_payment_refund('<ORDER_ID>', 700.00, 'R1', 'REF-1');`
- **Session B:** `SELECT public.record_payment_refund('<ORDER_ID>', 700.00, 'R2', 'REF-2');`
- **Expected:** First succeeds (`net = 350.00`); second fails with `Invalid refund amount 700.00. Net paid amount is 350.00.`
- **Expected DB State:** 1 `REFUND` row, `orders.amount_paid = 350.00`, `payment_status = 'PARTIALLY_PAID'`, 1 refund audit log.

## 5. Two Administrators Updating Same Delivery Simultaneously
- **Session A:** `SELECT public.update_delivery_status('<DELIV_ID>', 'PICKED_UP');`
- **Session B:** `SELECT public.update_delivery_status('<DELIV_ID>', 'PICKED_UP');`
- **Expected:** Serialized via `orders -> deliveries` lock order; first succeeds (`PICKED_UP`), second fails with `Delivery ... is already in status PICKED_UP.`
- **Expected DB State:** 1 `delivery_status_history` row for `PICKED_UP`, 1 audit log.

## 6. Cancellation and Payment Capture Occurring Simultaneously
- **Session A:** `SELECT public.cancel_order_atomic('<ORDER_ID>', 'User cancelled');`
- **Session B:** `SELECT public.process_razorpay_payment_event('evt_6', 'payment.captured', 'h6', '<ORDER_ID>', 'ord_1', 'pay_6', 105000, TRUE, 'INR');`
- **Expected Locking:** Both lock `orders FOR UPDATE` first.
  - If A commits first: order is `CANCELLED`; B fails with `Cannot apply payment webhook to a cancelled order.` (`amount_paid = 0.00`).
  - If B commits first: payment is `PAID` (`1050.00`); A cancels order, retains `1050.00` in ledger, and returns `refundable_amount = 1050.00`.
