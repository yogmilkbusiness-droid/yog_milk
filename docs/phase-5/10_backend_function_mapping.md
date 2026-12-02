# YOG MILK — Stage 5C: Backend Functions, Triggers & Views Mapping
*Server-Side Business Logic Specification*
*Date: 30 November 2026*

---

## 1. PostgreSQL RPC Functions (Transactional API)

| Function Name | Caller | Purpose & Atomic Guarantees |
|---|---|---|
| `is_ordering_window_open()` | Both Apps + `place_retailer_order` | Evaluates `NOW() AT TIME ZONE 'Asia/Kolkata'` against `ordering_schedules` and `ordering_schedule_exceptions`. Returns JSON/record (`is_open`, `reason`, `next_open_at`). |
| `place_retailer_order(p_items JSONB, p_payment_method payment_method, p_address_id UUID, p_instructions TEXT)` | Retailer App (`SECURITY DEFINER`) | Locks retailer row `FOR UPDATE`, checks `APPROVED`, checks `is_ordering_window_open()`, enforces Rule 4.4 (`PENDING` payment block), validates product availability & MOQ, calculates totals from authoritative DB prices, inserts `orders`, `order_items`, `deliveries`, `invoices`, `invoice_items`, `payments`, `order_status_history`, and `notifications`. |
| `cancel_retailer_order(p_order_id UUID, p_reason TEXT)` | Retailer App (`SECURITY DEFINER`) | Verifies ownership, allows cancel only if `order_status IN ('PLACED', 'CONFIRMED')` and `delivery_status = 'NOT_ASSIGNED'`, voids pending payment & invoice, re-evaluates Rule 4.4 block. |
| `admin_advance_order_status(p_order_id UUID, p_new_status order_status, p_notes TEXT)` | Admin Dashboard (`SECURITY DEFINER`) | Checks `is_admin_staff()`, enforces valid forward state transitions, updates `orders.order_status`, appends `order_status_history`, `audit_logs`, and `notifications`. |
| `admin_cancel_order(p_order_id UUID, p_reason TEXT)` | Admin Dashboard (`SECURITY DEFINER`) | Checks `is_admin_staff()`, cancels order, voids pending payment & invoice, releases Rule 4.4 block, logs audit & notification. |
| `record_manual_payment(p_order_id UUID, p_amount NUMERIC, p_method payment_method, p_receipt_number TEXT, p_notes TEXT)` | Admin Dashboard (`SECURITY DEFINER`) | Checks `ACCOUNTS_EXECUTIVE`/`SUPER_ADMIN`, requires non-empty `p_receipt_number` (OD-006), marks `payments` & `orders.payment_status = 'PAID'`, updates `invoices`, recalculates `retailers.has_pending_payment_block`, writes `audit_logs` & `notifications`. |
| `assign_delivery_driver(p_order_id UUID, p_driver_name TEXT, p_driver_phone TEXT, p_common_van_info TEXT)` | Admin Dashboard (`SECURITY DEFINER`) | ADR-013 compliant: sets `driver_name`, `driver_phone`, `common_van_info`, moves `delivery_status = 'ASSIGNED'`, syncs `orders.delivery_status`, appends `delivery_status_history` & `audit_logs`. |
| `update_delivery_status(p_delivery_id UUID, p_new_status delivery_status, p_failure_reason TEXT, p_follow_up TEXT, p_notes TEXT)` | Admin Dashboard (`SECURITY DEFINER`) | Updates `deliveries` & `orders.delivery_status`, sets `dispatched_at`/`delivered_at`, logs `delivery_status_history`, `audit_logs`, and `notifications`. |
| `admin_update_retailer_status(p_retailer_id UUID, p_status retailer_status, p_reason TEXT)` | Admin Dashboard (`SECURITY DEFINER`) | Updates `retailers.approval_status`, logs `retailer_timeline_events`, `audit_logs`, and `notifications`. |

---

## 2. Database Triggers

| Trigger Name | Table(s) | Behavior |
|---|---|---|
| `trg_set_updated_at` | All mutable tables | Automatically sets `NEW.updated_at = NOW()` on `UPDATE`. |
| `trg_prevent_audit_mutation` | `audit_logs`, `order_status_history`, `delivery_status_history` | Raises exception on `UPDATE` or `DELETE` to guarantee append-only immutability. |
| `trg_sync_retailer_pending_block` | `orders`, `payments` | Automatically recomputes `retailers.has_pending_payment_block` whenever an order/payment changes status. |
| `trg_protect_retailer_privileged_cols` | `retailers` | Blocks non-admin sessions from modifying `approval_status`, `has_pending_payment_block`, or `account_code` directly. |
| `trg_category_delete_guard` | `categories` | Handled by `ON DELETE RESTRICT` FK on `products.category_id` (prevents deleting non-empty categories). |

---

## 3. Reporting Views (`20261130000600_reporting_views.sql`)

| View Name | Purpose |
|---|---|
| `v_admin_dashboard_kpis` | Live counts of today's orders, pending COD amount, unassigned deliveries, pending approvals, and MTD revenue. |
| `v_retailer_360_summary` | Per-retailer aggregated `total_orders_count`, `delivered_orders_count`, `total_billed_value`, `total_payments_received`, `outstanding_balance`. |
| `v_daily_revenue_summary` | Daily grouped order count, gross billed, collected revenue, and COD pending for `/reports` charts. |
| `v_top_products_summary` | SKU-level total quantity, crates, and revenue across non-cancelled orders. |
