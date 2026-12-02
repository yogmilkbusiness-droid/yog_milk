# YOG MILK — Cloud Database Structure Verification (`DATABASE_STRUCTURE_VERIFICATION.md`)
*Date: 1 December 2026 | Project: `yog-milk-development` (`vnojbpbldezaxiszzgpc`, Postgres 17.12.0.002)*

---

## 1. Live `pg_catalog` vs Static Migration Inventory (Verified by Execution)

| Object Type | Expected (Static) | Live Cloud `pg_catalog` | Status / Explanation |
|---|---|---|---|
| **Migrations Applied** | 11 (+2 corrective) | **13** (`000100`–`001300`) | **MATCH** — `001200` (table grants) & `001300` (trigger bypass fix) added during Phase 5.2.3 |
| **Public Tables** | 24 | **24** | **MATCH** |
| **RLS-Enabled Tables** | 24 / 24 | **24 / 24** | **MATCH** (`0` unprotected tables) |
| **Custom Enums** | 13 | **13** | **MATCH** |
| **Application Functions** | 37 | **37** | **MATCH** (excluding extension-owned `pgcrypto` functions) |
| **Public Triggers** | 24 | **24** | **MATCH** |
| **RLS Policies (`public`)** | 39 | **39** | **MATCH** |
| **Storage Policies (`storage`)** | 7 | **7** | **MATCH** (`46` total policies) |
| **Custom Indexes (`idx_*`/`uq_*`)** | 43 (static defs) | **42** (live) | **EXPLAINED** — `uq_payment_tx_provider_id` was dropped and replaced by `uq_payment_tx_provider_payment_global` in `001000` |
| **Reporting Views** | 4 | **4** | **MATCH** |

---

## 2. Schema Linter & Advisors (`db lint --remote`, `db advisors --remote`)
- **`supabase db lint --remote`:** `No schema errors found` (`results: []`).
- **`supabase db advisors --remote`:** Zero `ERROR`-level findings. Informational/WARN items are expected `SECURITY DEFINER` RPCs (which enforce `auth.uid()`, role, and ownership inside) and `multiple_permissive_policies` on `SELECT` (`categories`, `products`, `ordering_schedules`, `ordering_schedule_exceptions`, `user_roles`).

---

## 3. Governance Invariants (Verified by Execution)
- **Zero Credit / Zero GST Columns:** `0` matches in `information_schema.columns`.
- **`DATABASE/schema.sql`:** `0` bytes (untouched).
- **Phase 4 Frontends:** Untouched (`yog_milk_retailer`, `yog_milk_admin`).
