# YOG MILK — Stage 5C: Database Implementation & Migration Plan
*Version-Controlled Supabase Migration Roadmap*
*Date: 30 November 2026*

---

## 1. Migration Sequence (`supabase/migrations/`)

All SQL will be structured into 7 deterministic, idempotent-friendly migration files under `supabase/migrations/`:

| Order | Migration File | Contents |
|---|---|---|
| 1 | `20261130000100_initial_schema.sql` | Custom enums, sequences (`seq_order_code`, `seq_delivery_code`, `seq_invoice_number`, `seq_payment_code`, `seq_retailer_code`), and all 21 core tables. |
| 2 | `20261130000200_constraints_and_indexes.sql` | Performance B-Tree/GIN indexes for foreign keys, `order_code`, `retailers.phone`, `payment_status = 'PENDING'`, `audit_logs.created_at`, and single-default-address partial unique index. |
| 3 | `20261130000300_functions_and_triggers.sql` | Code generators, `updated_at` triggers, append-only immutability triggers, `is_ordering_window_open()`, and all transactional RPCs (`place_retailer_order`, `record_manual_payment`, `assign_delivery_driver`, etc.). |
| 4 | `20261130000400_rls_policies.sql` | `ENABLE ROW LEVEL SECURITY` on all 21 tables, security helper functions, and fine-grained retailer/admin policies. |
| 5 | `20261130000500_storage_policies.sql` | Storage bucket definitions (`product-images`, `retailer-documents`, `invoices`, `payment-receipts`) and `storage.objects` RLS policies. |
| 6 | `20261130000600_reporting_views.sql` | Analytical views (`v_admin_dashboard_kpis`, `v_retailer_360_summary`, `v_daily_revenue_summary`, `v_top_products_summary`) and Realtime publication registration. |
| 7 | `20261130000700_seed_development_data.sql` | Canonical Western Maharashtra dairy seed data (`business_settings`, `ordering_schedules`, 5 categories, 6 SKUs, 6 canonical retailers, 4 canonical orders, payments, deliveries, invoices). |

---

## 2. Gate & Safety Rules

1. **Approval Gate:** Stage 5D (creating `supabase/` migrations) will **NOT** execute until the user explicitly reviews and approves Stages 5A + 5B + 5C.
2. **Legacy `DATABASE/schema.sql`:** Remains untouched (0 bytes) until user approves migration execution, or updated only as directed.
3. **Zero Credentials:** No API keys, service-role secrets, or passwords in any SQL file. Only `.env.example` placeholders.
