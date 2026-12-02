# YOG MILK — Phase 5.2.1 Concurrency Test Guide (`PHASE_5_2_1_CONCURRENCY_TEST_GUIDE.md`)
*Date: 1 December 2026*

All 8 dual-session `psql` concurrency scenarios are documented in [02_concurrency_two_session_tests.md](file:///d:/FreeLancing/YOG milk/YOG_MILK/supabase/tests/02_concurrency_two_session_tests.md):
1. Duplicate Razorpay Event IDs
2. Duplicate Provider Payment IDs (across different `event_id`s)
3. Simultaneous Payment Captures (overpayment prevention)
4. Payment Registration Conflicts (`register_razorpay_order`)
5. Simultaneous Delivery Assignments (`orders → deliveries` lock order)
6. Conflicting Delivery Status Changes
7. Concurrent Refund Attempts
8. Concurrent Audit Hash-Chain Writes (`pg_advisory_xact_lock(90421001)`)

**Execution Status:** **NOT EXECUTED** locally (`psql` and `docker` are not installed on this host).
