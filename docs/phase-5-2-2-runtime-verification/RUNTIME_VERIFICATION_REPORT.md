# YOG MILK — Phase 5.2.2 Runtime Verification Report (`RUNTIME_VERIFICATION_REPORT.md`)
*Date: 1 December 2026 | Validation Scope: Local Supabase / PostgreSQL Runtime*

---

## 1. Environment Details & Tool Versions

| Tool | Status | Observed Output / Version |
|---|---|---|
| **Supabase CLI (`supabase`)** | **NOT INSTALLED** | `Get-Command supabase` returned not found |
| **Docker Desktop (`docker`)** | **NOT INSTALLED** | `Get-Command docker` returned not found |
| **PostgreSQL Client (`psql`)** | **NOT INSTALLED** | `Get-Command psql` returned not found |
| **Git (`git`)** | **INSTALLED** | `git version 2.53.0.windows.1` (`C:\Program Files\Git\cmd\git.exe`) |

---

## 2. Local Database Initialization & Migration Execution

| Step | Command | Status | Reason |
|---|---|---|---|
| Local stack start | `supabase start` | **BLOCKED** | `supabase` CLI and `docker` not installed |
| Clean migration reset | `supabase db reset` | **BLOCKED** | Requires running local Supabase PostgreSQL container |
| 11 Migrations (`000100`–`001100`) runtime apply | `supabase db reset` / `push` | **BLOCKED** | No PostgreSQL runtime available |

---

## 3. Static Migration & Object Inventory (Observed from `.sql` Files)

| Object Type | Static Count | Notes |
|---|---|---|
| Chronological Migrations | 11 | `20261130000100` through `20261201001100_phase_5_2_2_corrective_hardening.sql` |
| Tables (`CREATE TABLE`) | 24 | All 24 have `ENABLE ROW LEVEL SECURITY` (`Missing RLS: 0`) |
| Custom Enums | 13 | Verified in `000100_initial_schema.sql` |
| Unique Functions | 37 | Static definition count |
| Unique Triggers | 24 | Static definition count |
| Unique Policies | 46 | 39 table + 7 storage |
| Unique Indexes | 43 | Static definition count |
| Views | 4 | `security_invoker = TRUE` |
| `DATABASE/schema.sql` | 0 bytes | Untouched |
| Frontend (`yog_milk_retailer`, `yog_milk_admin`) | Untouched | Verified clean via `git status --short` |

> **Important:** Static counts are derived from SQL migration source files, **not** from a live PostgreSQL `pg_catalog` query.

---

## 4. Verification Suite (`01_database_verification_suite.sql`) & Security / Integrity Status

| Category | Status | Details |
|---|---|---|
| Group A: Razorpay Payment Lifecycle (`FAILED -> PAID`, `p_amount_paise`) | **BLOCKED** | Requires live PostgreSQL runtime |
| Group B: Webhook Event ID & Payload Integrity | **BLOCKED** | Requires live PostgreSQL runtime |
| Group C: Authorization, Document Verification & Privileges | **BLOCKED** | Requires live PostgreSQL runtime |
| Group D: Delivery Workflow & Redelivery | **BLOCKED** | Requires live PostgreSQL runtime |
| Group E: Cancellation & Refund Lifecycle | **BLOCKED** | Requires live PostgreSQL runtime |
| Group F: Runtime Catalog Checks (`pg_tables`, `pg_proc.proconfig`, `has_function_privilege`) | **BLOCKED** | Requires live PostgreSQL runtime |
| Database Integrity Audit (Live Data) | **BLOCKED** | No database instance running |
| Static Governance Check (0 credit/GST columns, 24/24 RLS, overload drop) | **PASS** | Verified via PowerShell static scan |

---

## 5. Installation Commands for Missing Tools (Windows)
1. **Docker Desktop:** Install from https://docs.docker.com/desktop/install/windows-install/
2. **Supabase CLI & `psql` (via Scoop):**
   ```powershell
   scoop bucket add supabase https://github.com/supabase/scoop-bucket.git
   scoop install supabase postgresql
   ```
3. **Run Validation Once Installed:**
   ```powershell
   supabase start
   supabase db reset
   psql "postgresql://postgres:postgres@127.0.0.1:54322/postgres" -f supabase/tests/01_database_verification_suite.sql
   ```
