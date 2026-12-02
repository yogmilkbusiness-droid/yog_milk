# YOG MILK — Phase 5.2.2 Inspection Report (`PHASE_5_2_2_INSPECTION_REPORT.md`)
*Pre-Implementation Read-Only Inspection of `supabase/migrations/` (`000100`–`001000`)*
*Date: 1 December 2026*

---

## 1. Migration Sequence & Schema Verified
- **Latest migration:** `20261201001000_phase_5_2_1_corrective_hardening.sql`.
- **Next valid chronological migration:** `20261201001100_phase_5_2_2_corrective_hardening.sql`.
- **Inspected objects:** `payments`, `payment_transactions`, `payment_webhook_events`, `orders`, `deliveries`, `trg_payment_tx_immutable`, `paise_to_rupees()`, `register_razorpay_order()`, `process_razorpay_payment_event()`, `recompute_order_payment_totals()`, `01_database_verification_suite.sql`, `02_concurrency_two_session_tests.md`.

---

## 2. Confirmed Issues Requiring Phase 5.2.2 Correction

| ID | File & Object | Confirmed Defect | Required Phase 5.2.2 Correction |
|---|---|---|---|
| **I1** | `000300`: `trg_payment_tx_immutable` on `payment_transactions` | Blocks ALL `UPDATE`s (`prevent_append_only_mutation()`), which would block upgrading a `FAILED` Razorpay attempt to `PAID`. | Replace with `protect_payment_transactions_immutability()`: always block `DELETE`; block `UPDATE` on `PAID`/`REFUNDED` rows; allow `service_role` ONLY to upgrade `FAILED -> PAID` while keeping amount, order, retailer, and `provider_payment_id` immutable. |
| **I2** | `001000`: `process_razorpay_payment_event()` | Treats an existing `FAILED` transaction followed by `payment.captured` for the same `provider_payment_id` as a conflict. | Implement full `FAILED -> PAID` upgrade lifecycle while preserving `uq_payment_tx_provider_payment_global`, rejecting `PAID -> FAILED` downgrades, and rejecting order/amount mismatches. |
| **I3** | `001000`: `process_razorpay_payment_event(..., p_amount NUMERIC, ...)` | Accepts `NUMERIC` rupees while Razorpay webhooks use integer paise, creating unit ambiguity. | Drop the 9-arg `NUMERIC` overload and replace with `p_amount_paise BIGINT`, converting internally via `public.paise_to_rupees(BIGINT)` with `> 0` and `NUMERIC(10,2)` range validation. |
| **I4** | `001000`: `payment_webhook_events` conflict handling | `ON CONFLICT (event_id) DO NOTHING` returns idempotent skip without checking whether `event_type` or `payload_hash` differs; `payment_webhook_events` lacks an immutability trigger. | Verify `event_type` and `payload_hash` on duplicate `event_id` (skip only if identical; reject if conflicting) and add `trg_webhook_events_immutable` (`BEFORE UPDATE OR DELETE`). |
| **I5** | `001000`: `uq_payment_tx_provider_payment_global` | Created without a preflight duplicate-data check. | Add explicit `DO $$` preflight checks for duplicate `provider_payment_id` and `provider_order_id` before index creation/verification. |
| **I6** | `01_database_verification_suite.sql` & `02_concurrency_two_session_tests.md` | Need full executable tests for `FAILED -> PAID`, `p_amount_paise`, conflicting `event_id` payloads, and 6 required two-session concurrency scenarios. | Expand both test files with isolated fixtures and full rollback. |
