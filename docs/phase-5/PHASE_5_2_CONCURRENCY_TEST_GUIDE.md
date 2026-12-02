# YOG MILK — Phase 5.2 Concurrency Test Guide (`PHASE_5_2_CONCURRENCY_TEST_GUIDE.md`)
*Date: 1 December 2026*

The executable dual-session `psql` test scenarios are maintained in [02_concurrency_two_session_tests.md](file:///d:/FreeLancing/YOG milk/YOG_MILK/supabase/tests/02_concurrency_two_session_tests.md), covering:

1. **Duplicate Razorpay Webhook Events** (`event_id` idempotency)
2. **Duplicate Provider Payment IDs** (`provider_payment_id` idempotency)
3. **Simultaneous Manual Payment Updates** (overpayment prevention via `orders FOR UPDATE`)
4. **Simultaneous Delivery Assignment** (`orders -> deliveries` lock order)
5. **Conflicting Delivery Transitions** (deadlock-free serialization)
6. **Concurrent Refund Requests** (over-refund prevention)
7. **Concurrent Audit Hash-Chain Writes** (`pg_advisory_xact_lock(90421001)`)

**Execution Status:** **NOT EXECUTED** locally (`psql` and `docker` are not installed on this host).
