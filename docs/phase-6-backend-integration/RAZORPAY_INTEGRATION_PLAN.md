# YOG MILK — Razorpay Integration Plan (`RAZORPAY_INTEGRATION_PLAN.md`)
*Date: 1 December 2026*

---

## 1. End-to-End Online Payment Flow (Zero Client Trust)
1. **Order Creation (Flutter):** Retailer submits cart on `CheckoutScreen` with `paymentMethod = ONLINE` → Flutter calls `place_retailer_order()` RPC → returns `order_id` (`payment_status = 'PENDING'`).
2. **Gateway Order Creation (Edge Function):** Flutter calls `create-razorpay-order` with `order_id`. Edge Function verifies JWT ownership, reads `total_payable - amount_paid` from `orders`, converts to integer paise (`Math.round(remaining * 100)`), creates Razorpay Order (`currency: 'INR'`, `notes: { yog_order_id }`), and calls `register_razorpay_order(order_id, razorpay_order_id)`.
3. **Checkout UI (Flutter):** Opens Razorpay Checkout SDK using public `RAZORPAY_KEY_ID` + `razorpay_order_id`. Client-side success callback transitions UI to `VerifyingPaymentScreen` (subscribing via Supabase Realtime to `orders.payment_status`) — **never** marking the order paid from client callback!
4. **Webhook Settlement (Edge Function):** Razorpay posts `payment.captured` / `payment.failed` / `order.paid` to `razorpay-webhook`. Edge Function verifies `X-Razorpay-Signature` HMAC-SHA256, computes SHA-256 `payload_hash` of raw body, and calls `process_razorpay_payment_event(..., p_amount_paise, ...)` as `service_role`.
5. **Failed → Captured & Idempotency:** Handled atomically in PostgreSQL (`001100_phase_5_2_2_corrective_hardening.sql`), upgrading `FAILED` → `PAID` without duplicate rows and rejecting conflicting `event_id` payloads.
6. **Refunds:** Admin records refunds via `record_payment_refund()` (or future Razorpay Refund API call + `record_payment_refund()` once auto-refund policy is finalized).
