# YOG MILK — Phase 5.2.2 Concurrency Test Guide (`PHASE_5_2_2_CONCURRENCY_TEST_GUIDE.md`)
*Date: 1 December 2026*

All 6 required two-session `psql` concurrency tests are documented with Session A/B SQL, expected locking, and expected final DB state in [02_concurrency_two_session_tests.md](file:///d:/FreeLancing/YOG milk/YOG_MILK/supabase/tests/02_concurrency_two_session_tests.md):
1. Identical Razorpay webhook events arriving simultaneously
2. Failed and captured events arriving simultaneously for the same payment ID
3. Two different payment IDs attempting to settle the same order
4. Two refund requests attempting to refund the same payment
5. Two administrators attempting to update the same delivery
6. Cancellation and payment capture occurring simultaneously

**Execution Status:** **NOT EXECUTED** locally (`psql` and `docker` not installed).
