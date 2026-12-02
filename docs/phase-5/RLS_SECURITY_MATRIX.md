# YOG MILK — RLS Security Matrix (`RLS_SECURITY_MATRIX.md`)
*Zero-Trust Access Control Across All 24 Tables & 4 Storage Buckets (Phase 5.1)*
*Date: 1 December 2026*

---

## 1. Table-by-Table RLS Matrix

| # | Table | Anonymous (`anon`) | Retailer (`authenticated`) | Admin Staff (`is_admin_staff()`) | Super Admin (`SUPER_ADMIN`) |
|---|---|---|---|---|---|
| 1 | `profiles` | None | `SELECT`, `INSERT`, `UPDATE` own (`id = auth.uid()`) | `SELECT` all | `SELECT` all |
| 2 | `user_roles` | None | None | `SELECT` own | `ALL` |
| 3 | `retailers` | None | `SELECT` own; `INSERT` own (`WAITING_APPROVAL`); `UPDATE` non-privileged cols | `SELECT` all; status via `admin_update_retailer_status()` | `SELECT` all; status via RPC |
| 4 | `retailer_addresses` | None | `ALL` own (`retailer_id = current_retailer_id()`) | `SELECT` all | `ALL` |
| 5 | `retailer_documents` | None | `SELECT` own; `INSERT` own ONLY (`PENDING_REVIEW`, `verified_at/by IS NULL`) | `SELECT`, `UPDATE` via `admin_verify_retailer_document()` | `SELECT`, `UPDATE` via RPC |
| 6 | `retailer_timeline_events` | None | `SELECT` own | `SELECT`, `INSERT` all (append-only) | `SELECT`, `INSERT` all |
| 7 | `categories` | None | `SELECT` where `is_visible = TRUE` | `ALL` | `ALL` |
| 8 | `products` | None | `SELECT` where `is_active = TRUE` | `ALL` | `ALL` |
| 9 | `ordering_schedules` | None | `SELECT` (`auth.uid() IS NOT NULL`) | `ALL` | `ALL` |
| 10 | `ordering_schedule_exceptions` | None | `SELECT` (`auth.uid() IS NOT NULL`) | `ALL` | `ALL` |
| 11 | `orders` | None | `SELECT` own; mutate via `place_retailer_order()` / `cancel_order_atomic()` | `SELECT` all; mutate via RPCs | `SELECT` all; mutate via RPCs |
| 12 | `order_items` | None | `SELECT` own (via `orders`) | `SELECT` all | `SELECT` all |
| 13 | `order_status_history` | None | `SELECT` own (append-only) | `SELECT` all (append-only) | `SELECT` all |
| 14 | `payments` | None | `SELECT` own | `SELECT` all; mutate via `record_manual_payment()` / `record_payment_refund()` | `SELECT` all; mutate via RPCs |
| 15 | `payment_transactions` | None | `SELECT` own (append-only) | `SELECT` all (append-only) | `SELECT` all |
| 16 | `payment_webhook_events` | None | None | `SELECT` (`ACCOUNTS_EXECUTIVE` only) | `SELECT` |
| 17 | `deliveries` | None | `SELECT` own | `SELECT` all; mutate via `assign_delivery_driver()` / `update_delivery_status()` | `SELECT` all; mutate via RPCs |
| 18 | `delivery_status_history` | None | `SELECT` own (append-only) | `SELECT` all (append-only) | `SELECT` all |
| 19 | `invoices` | None | `SELECT` own | `SELECT` all | `SELECT` all |
| 20 | `invoice_items` | None | `SELECT` own (via `invoices`) | `SELECT` all | `SELECT` all |
| 21 | `notifications` | None | `SELECT` own or `APPROVED` broadcast; `UPDATE` `is_read`/`read_at` ONLY (via `mark_notification_read()`) | `SELECT`, `INSERT`, `UPDATE` | `SELECT`, `INSERT`, `UPDATE` |
| 22 | `business_settings` | None | `SELECT` (`auth.uid() IS NOT NULL`) | `SELECT` | `SELECT`, `UPDATE` |
| 23 | `audit_logs` | None | None | `SELECT` all (append-only, hash-chained) | `SELECT` all + `verify_audit_log_chain()` |
| 24 | `device_tokens` | None | `ALL` own (`user_id = auth.uid()`) via `register_device_token()` | `SELECT` all | `SELECT` all |

---

## 2. Storage Bucket Matrix

| Bucket | Public? | Size Limit | Allowed MIME Types | Read | Write / Delete |
|---|---|---|---|---|---|
| `product-images` | Yes | 5 MB | `image/jpeg`, `image/png`, `image/webp` | Public | `is_admin_staff()` |
| `retailer-documents` | No | 5 MB | `image/jpeg`, `image/png`, `image/webp`, `application/pdf` | `<retailer_id>/*` or Admin | `<retailer_id>/*` (no `..`) or Admin |
| `invoices` | No | 5 MB | `application/pdf` | `<retailer_id>/*` or Admin | `service_role` only |
| `payment-receipts` | No | 5 MB | `image/jpeg`, `image/png`, `image/webp`, `application/pdf` | `SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE` | `SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE` |
