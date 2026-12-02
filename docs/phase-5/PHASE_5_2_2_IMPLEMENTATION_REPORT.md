# YOG MILK — Phase 5.2.2 Implementation Report (`PHASE_5_2_2_IMPLEMENTATION_REPORT.md`)
*Date: 1 December 2026 | Migration: `20261201001100_phase_5_2_2_corrective_hardening.sql`*

---

## 1. Corrections Implemented
1. **Razorpay `FAILED → PAID` Lifecycle:** Replaced `trg_payment_tx_immutable`'s blanket `UPDATE` block with `protect_payment_transactions_immutability()`, allowing `service_role` ONLY to upgrade `FAILED → PAID` while keeping `DELETE` blocked and `PAID`/`REFUNDED` rows & financial columns immutable. `process_razorpay_payment_event()` now handles `no tx`, `FAILED → PAID`, repeat `FAILED`/`PAID` skips, and rejects `PAID → FAILED` downgrades or order/amount mismatches.
2. **Unambiguous Paise Contract (`p_amount_paise BIGINT`):** Dropped the stale `NUMERIC` overload of `process_razorpay_payment_event()` and implemented `p_amount_paise BIGINT` converted internally via hardened `paise_to_rupees(BIGINT)` (rejects `NULL`, `<= 0`, and `> 9,999,999,999` paise). Failed events also require strictly positive `p_amount_paise` matching the attempted gateway paise amount.
3. **Webhook Event ID & Payload Integrity:** Added `trg_webhook_events_immutable` (`BEFORE UPDATE OR DELETE` on `payment_webhook_events`). On duplicate `event_id`, `process_razorpay_payment_event()` verifies both `event_type` and `payload_hash` match before returning an idempotent skip; conflicting payloads raise an exception.
4. **Existing-Data Preflight:** Added preflight checks for duplicate `provider_payment_id` and `provider_order_id` prior to unique index creation/verification.

## 2. Database Object Inventory Comparison (Phase 5.2.1 → Phase 5.2.2)

| Object Type | Phase 5.2.1 | Phase 5.2.2 | Change |
|---|---|---|---|
| Migrations | 10 | **11** | `+1` (`20261201001100_phase_5_2_2_corrective_hardening.sql`) |
| Enums | 13 | **13** | Unchanged |
| Tables | 24 | **24** | Unchanged (`24/24` RLS enabled) |
| Unique Policies | 46 | **46** | Unchanged |
| Unique Indexes | 43 | **43** | Verified preflight on `uq_payments_provider_order_id` & `uq_payment_tx_provider_payment_global` |
| Unique Functions | 36 | **37** | `+1` (`protect_payment_transactions_immutability()`); replaced `process_razorpay_payment_event` `NUMERIC` overload with `BIGINT` |
| Unique Triggers | 23 | **24** | `+1` (`trg_webhook_events_immutable`); updated `trg_payment_tx_immutable` |
| Views | 4 | **4** | Unchanged |
