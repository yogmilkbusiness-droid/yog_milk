# YOG MILK — Cloud Two-Session Concurrency Test Report (`CONCURRENCY_TEST_REPORT.md`)
*Date: 1 December 2026 | Project: `yog-milk-development` (`vnojbpbldezaxiszzgpc`)*

---

## 1. Execution Method
Each concurrency scenario was executed using **two genuinely independent parallel OS processes** (`npx --yes supabase@latest db query --remote --yes`) against isolated `CONC-1` through `CONC-6` test orders on `yog-milk-development`.

---

## 2. Scenario Results (Verified by Actual Parallel Execution)

| # | Scenario | Session A Result | Session B Result | Final DB State | Status |
|---|---|---|---|---|---|
| **1** | Simultaneous Duplicate Razorpay Webhook (`CONC-4`, `evt_conc_4_dup`) | `{"payment_status":"PAID","success":true}` | `{"idempotent_skip":true,"reason":"duplicate_event_id","success":true}` | 1 tx row, `PAID`, `1050.00` | **PASS** |
| **2** | Simultaneous Different Payment IDs on Same Order (`CONC-2`, `pay_conc_2a` vs `pay_conc_2b`) | Committed `PAID` (`1050.00`) | `ERROR: P0001: Order YM-2026-010006 has no remaining payable balance.` | 1 tx row, `PAID`, `1050.00` | **PASS** |
| **3** | Concurrent `payment.failed` + `payment.captured` for Same Payment ID (`CONC-3`, `pay_conc_3_iso`) | `{"payment_status":"PENDING","success":true}` | `{"payment_status":"PAID","success":true,"upgraded_from_failed":true}` | 1 upgraded tx row (`PAID`), `1050.00` | **PASS** |
| **4** | Cross-Order `provider_payment_id` Reuse (`pay_lifecycle_1` / `pay_conc_1`) | Verified in `01_database_verification_suite.sql` (`conflicts with existing`) | — | Zero duplicate `provider_payment_id` (`dup_pay = 0`) | **PASS** |
| **5** | Two Admins Updating Same Delivery to `PICKED_UP` (`CONC-5`, `YMD-2026-010009`) | `{"delivery_code":"YMD-2026-010009","delivery_status":"PICKED_UP","success":true}` | `ERROR: P0001: Delivery YMD-2026-010009 is already in status PICKED_UP.` | 1 `PICKED_UP` history row | **PASS** |
| **6** | Concurrent Refund Requests (`CONC-6`, `700.00` + `700.00` on `1050.00`) | `{"order_code":"YM-2026-010010","payment_status":"PARTIALLY_PAID","success":true}` | `ERROR: P0001: Invalid refund amount 700.00. Net paid amount is 350.00.` | Net `350.00` (`PARTIALLY_PAID`) | **PASS** |

---

## 3. Post-Concurrency Database Integrity Audit (Verified by Execution)
- `dup_ord` (duplicate `provider_order_id`): **`0`**
- `dup_pay` (duplicate `provider_payment_id`): **`0`**
- `orphans` (orphan `payment_transactions`): **`0`**
- `mismatched` (`orders.amount_paid` vs `payment_transactions` net sum): **`0`**
- `no_rls` (tables missing RLS): **`0`**
- *Note on Test Records:* `CONC-1` through `CONC-6` test records remain in `yog-milk-development` (marked `CONC-*` in `special_instructions`) because append-only triggers & `ON DELETE RESTRICT` foreign keys intentionally prohibit deleting committed financial/audit records. `ordering_schedules` was restored to `07:00:00–17:00:00` Mon–Sat (`{1,2,3,4,5,6}`).
