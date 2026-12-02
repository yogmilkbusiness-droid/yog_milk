# YOG MILK — Cloud SQL Verification Suite Report (`SQL_TEST_REPORT.md`)
*Date: 1 December 2026 | Project: `yog-milk-development` (`vnojbpbldezaxiszzgpc`)*

---

## 1. Execution Summary
- **Suite Executed:** `supabase/tests/01_database_verification_suite.sql` (wrapped in `BEGIN; ... ROLLBACK;`)
- **Runner:** `npx --yes supabase@latest db query --remote --yes -f supabase/tests/01_database_verification_suite.sql`
- **Final Run Exit Code:** **`0`** (`SUITE_EXIT_CODE=0`)
- **Post-Suite Cleanup Verification:** `retailers = 0`, `orders = 0`, `payments = 0`, `payment_transactions = 0`, `payment_webhook_events = 0`, `audit_logs = 0` (clean rollback confirmed).

---

## 2. Test Case Results (Verified by Actual Execution)

| Group | Test Scenario | Status | Evidence / Notes |
|---|---|---|---|
| **A** | Razorpay `register_razorpay_order()`, unregistered rejection, idempotency, reassignment rejection, cross-order `provider_order_id` rejection | **PASS** | Executed in cloud suite (`EXIT 0`) |
| **A/B** | `process_razorpay_payment_event(..., p_amount_paise BIGINT, ...)`: `payment.captured`, `order.paid`, `payment.failed` consistency, exact amount, currency `INR`, `paise_to_rupees(105050)=1050.50` | **PASS** | Executed in cloud suite (`EXIT 0`) |
| **A/B** | `FAILED → PAID` single-row upgrade (`1` tx row), repeat `FAILED`/`PAID` skips, `PAID → FAILED` downgrade rejection, cross-order `provider_payment_id` conflict, conflicting `payload_hash` rejection | **PASS** | Executed in cloud suite (`EXIT 0`) |
| **C** | `retailer_documents` self-verification blocked, `admin_verify_retailer_document` (`ACCOUNTS_EXECUTIVE`), `DISPATCH_COORDINATOR` blocked | **PASS** | Executed in cloud suite (`EXIT 0`) |
| **D** | Delivery prerequisites (`READY_FOR_DELIVERY`), `DELIVERY_FAILED`, reassignment, redelivery to `DELIVERED`, order sync | **PASS** | Executed in cloud suite (`EXIT 0`) |
| **E** | Partial refund (`200.00`), duplicate refund ref rejection, cancellation after partial refund (`refundable_amount` = net), repeat cancel rejection | **PASS** | Executed in cloud suite (`EXIT 0`) |
| **F** | `24/24` RLS, `0` credit/GST columns, robust `proconfig` `search_path`, single `BIGINT` Razorpay overload, `service_role`-only grants, `pgcrypto` `pg_depend`, `verify_audit_log_chain()` | **PASS** | Executed in cloud suite (`EXIT 0`) |

*(Note: During initial runs before corrective migrations `001200` and `001300`, two real cloud defects were caught and fixed — see [FAILED_TESTS_AND_CORRECTIONS.md](file:///d:/FreeLancing/YOG milk/YOG_MILK/docs/phase-5-2-3-cloud-verification/FAILED_TESTS_AND_CORRECTIONS.md).)*
