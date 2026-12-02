# YOG MILK — Stage 5C: Row Level Security (RLS) Matrix
*Zero-Trust Tenant Isolation & Role-Based Access Control*
*Date: 30 November 2026*

---

## 1. Security Helper Functions (`SECURITY DEFINER`)

To prevent RLS infinite recursion and enforce server-verified identity:
- `public.is_admin_staff()` → Returns `TRUE` if `auth.uid()` exists in `user_roles` with `is_active = TRUE`.
- `public.has_admin_role(allowed_roles admin_role[])` → Returns `TRUE` if `auth.uid()` holds an active role in `allowed_roles`.
- `public.current_retailer_id()` → Returns `id` from `retailers` where `user_id = auth.uid()`.

---

## 2. Table-by-Table RLS Access Matrix

| Table | RLS Enabled | Retailer (`auth.uid()`) | Admin Staff (`is_admin_staff()`) |
|---|---|---|---|
| `profiles` | YES | `SELECT` / `UPDATE` own row (`id = auth.uid()`) | `SELECT` all |
| `user_roles` | YES | No access (`FALSE`) | `SELECT` own; `ALL` for `SUPER_ADMIN` only |
| `retailers` | YES | `SELECT` own; `INSERT` own on signup; `UPDATE` non-privileged fields only (cannot change `approval_status` or `has_pending_payment_block`) | `SELECT` all; `UPDATE` via RPC/Admin |
| `retailer_addresses` | YES | `SELECT` / `INSERT` / `UPDATE` / `DELETE` own (`retailer_id = current_retailer_id()`) | `SELECT` all |
| `retailer_documents` | YES | `SELECT` / `INSERT` own | `SELECT` / `UPDATE` all |
| `retailer_timeline_events` | YES | `SELECT` own | `SELECT` / `INSERT` all (append-only) |
| `categories` | YES | `SELECT` where `is_visible = TRUE` | `ALL` |
| `products` | YES | `SELECT` where `is_active = TRUE` | `ALL` |
| `ordering_schedules` | YES | `SELECT` all (needed for live countdown gate) | `ALL` |
| `ordering_schedule_exceptions` | YES | `SELECT` all | `ALL` |
| `orders` | YES | `SELECT` own (`retailer_id = current_retailer_id()`); `INSERT`/`UPDATE` ONLY via trusted RPCs (`place_retailer_order`, `cancel_retailer_order`) | `SELECT` all; `UPDATE` via RPC |
| `order_items` | YES | `SELECT` own (via `orders.retailer_id`) | `SELECT` all |
| `order_status_history` | YES | `SELECT` own (via `orders.retailer_id`) | `SELECT` all (append-only) |
| `payments` | YES | `SELECT` own (`retailer_id = current_retailer_id()`) | `SELECT` all; `INSERT`/`UPDATE` via `record_manual_payment` RPC (`ACCOUNTS_EXECUTIVE` / `SUPER_ADMIN`) |
| `payment_webhook_events` | YES | No access | `SELECT` for `SUPER_ADMIN` / `ACCOUNTS_EXECUTIVE` (Service Role writes) |
| `deliveries` | YES | `SELECT` own (`retailer_id = current_retailer_id()`) | `SELECT` / `UPDATE` (`DISPATCH_COORDINATOR` / `SUPER_ADMIN`) |
| `delivery_status_history` | YES | `SELECT` own | `SELECT` / `INSERT` all (append-only) |
| `invoices` | YES | `SELECT` own (`retailer_id = current_retailer_id()`) | `SELECT` all |
| `invoice_items` | YES | `SELECT` own (via `invoices.retailer_id`) | `SELECT` all |
| `notifications` | YES | `SELECT` / `UPDATE (is_read, read_at)` where `recipient_user_id = auth.uid()` or broadcast (`recipient_role = 'RETAILER' AND recipient_user_id IS NULL`) | `SELECT` / `INSERT` / `UPDATE` |
| `business_settings` | YES | `SELECT` all (for supplier info & invoice header) | `UPDATE` for `SUPER_ADMIN` only |
| `audit_logs` | YES | No access (`FALSE`) | `SELECT` all; `INSERT` via triggers/RPC only (never `UPDATE` or `DELETE`) |

---

## 3. Critical Financial & Privilege Escalation Protections

1. **Retailer Cannot Self-Approve:** `retailers` `BEFORE UPDATE` trigger or RLS `WITH CHECK` prevents a non-admin session from altering `approval_status`, `has_pending_payment_block`, or `account_code`.
2. **Retailer Cannot Fake Paid Status:** Direct `INSERT`/`UPDATE` on `orders`, `payments`, and `invoices` is denied to authenticated retailer roles; all mutations flow through `SECURITY DEFINER` RPCs (`place_retailer_order`, `cancel_retailer_order`) or server-side Edge Functions (Razorpay webhook).
3. **Strict Tenant Isolation:** Every retailer-scoped policy binds to `retailer_id = public.current_retailer_id()`, guaranteeing Retailer A can never read Retailer B's orders, payments, invoices, or addresses.
