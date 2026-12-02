# YOG MILK — Database Test & Verification Report (`12_database_test_report.md`)
*Date: 1 December 2026 (Phase 5.1)*

---

## 1. Environment & Execution Honesty Notice

- **Host CLI Check:** `supabase` (**NOT INSTALLED**), `psql` (**NOT INSTALLED**), `docker` (**NOT INSTALLED**).
- **Execution Boundary:** Runtime SQL tests in `01_database_verification_suite.sql` and `02_concurrency_two_session_tests.md` are **NOT EXECUTED** on this host. Only static SQL & governance checks were executed.

---

## 2. Static SQL & Governance Verification (Executed)

| Test Name | Expected | Actual Observed Result | Status |
|---|---|---|---|
| Migration File Sequence | 8 ordered migrations (`000100`–`000800`) | 8 files (`000700` defaults only, `000800` Phase 5.1, `seed.sql` separated) | **PASS** |
| Core Table & RLS Coverage | 24 tables, 24 RLS enabled | 24 tables, 24 RLS enabled, 46 unique policies | **PASS** |
| Application Functions & Triggers | Synchronized counts, `SET search_path = ''` | 32 functions, 23 triggers, 4 views | **PASS** |
| Zero Credit & Non-GST (ADR-002, ADR-010) | 0 credit/GST columns | 0 credit hits, 0 GST hits | **PASS** |
| `DATABASE/schema.sql` Gate | 0 bytes | 0 bytes | **PASS** |

---

## 3. Runtime Verification Suite (`01_database_verification_suite.sql` & `02_concurrency_two_session_tests.md`)

| Scenario | Status | Reason |
|---|---|---|
| Clean migration & seed execution (`supabase db reset`) | **NOT EXECUTED** | `supabase` / `docker` not installed locally |
| C1: Retailer document self-verification blocked / Admin verify works | **NOT EXECUTED** | Requires live PostgreSQL/Supabase |
| C2: Notification content/recipient immutable / `mark_notification_read` | **NOT EXECUTED** | Requires live PostgreSQL/Supabase |
| C3: Authoritative delivery progression & order sync | **NOT EXECUTED** | Requires live PostgreSQL/Supabase |
| C4: Cancellation delivery history & partial/paid retention | **NOT EXECUTED** | Requires live PostgreSQL/Supabase |
| C5: Canonical audit hash-chain & `verify_audit_log_chain()` | **NOT EXECUTED** | Requires live PostgreSQL/Supabase |
| Groups A–H: Auth, Retailer A/B isolation, cumulative payments, refunds, `proacl` | **NOT EXECUTED** | Requires live PostgreSQL/Supabase |
| Two-session concurrency tests (`02_concurrency_two_session_tests.md`) | **NOT EXECUTED** | Requires 2 independent `psql` sessions |
