# YOG MILK — Database Schema Documentation (`DATABASE_SCHEMA_DOCUMENTATION.md`)
*Authoritative PostgreSQL 15+ Schema Reference (24 Tables, 13 Enums, 4 Views)*
*Date: 1 December 2026 (Phase 5.1 Synchronized)*

---

## 1. Custom Enum Types (13)

| Enum | Values |
|---|---|
| `app_language` | `en`, `hi`, `mr` |
| `admin_role` | `SUPER_ADMIN`, `DISPATCH_COORDINATOR`, `ACCOUNTS_EXECUTIVE`, `WAREHOUSE_SUPERVISOR` |
| `retailer_status` | `WAITING_APPROVAL`, `APPROVED`, `SUSPENDED`, `BLOCKED`, `REJECTED`, `DEACTIVATED` |
| `document_type` | `FSSAI_LICENSE`, `SHOP_ESTABLISHMENT`, `IDENTITY_PROOF`, `STOREFRONT_PHOTO` |
| `document_status` | `PENDING_REVIEW`, `VERIFIED`, `REJECTED` |
| `order_status` | `PLACED`, `CONFIRMED`, `PROCESSING`, `READY_FOR_DELIVERY`, `OUT_FOR_DELIVERY`, `DELIVERED`, `CANCELLED`, `DELIVERY_FAILED` |
| `payment_status` | `PENDING`, `PROCESSING`, `PAID`, `FAILED`, `PARTIALLY_PAID`, `REFUNDED`, `VOIDED` |
| `payment_method` | `COD`, `ONLINE`, `UPI`, `BANK_TRANSFER` |
| `payment_tx_type` | `PAYMENT`, `REFUND` |
| `delivery_status` | `NOT_ASSIGNED`, `ASSIGNED`, `PICKED_UP`, `OUT_FOR_DELIVERY`, `DELIVERED`, `DELIVERY_FAILED`, `RETURNED` |
| `invoice_status` | `ISSUED`, `PAID`, `VOIDED` |
| `notification_category` | `ORDERS`, `DELIVERIES`, `PAYMENTS`, `SYSTEM`, `BROADCASTS` |
| `notification_priority` | `LOW`, `NORMAL`, `HIGH`, `URGENT` |

---

## 2. Core Tables Inventory (24 Tables)

| # | Table | Primary Key | Key Foreign Keys / Relationships | Purpose |
|---|---|---|---|---|
| 1 | `profiles` | `id` (`auth.users.id`) | `auth.users(id)` | Authenticated user profile & `preferred_language`. |
| 2 | `user_roles` | `id` | `user_id -> profiles(id)` | Admin staff RBAC role assignment. |
| 3 | `retailers` | `id` | `user_id -> profiles(id)`, `verified_by -> profiles(id)` | B2B shop profile, auto-generated `account_code`, `approval_status`, `has_pending_payment_block`. |
| 4 | `retailer_addresses` | `id` | `retailer_id -> retailers(id)` | Multiple delivery drop points (max 1 default via `uq_retailer_default_address`). |
| 5 | `retailer_documents` | `id` | `retailer_id -> retailers(id)` | KYC document metadata & admin-only verification fields. |
| 6 | `retailer_timeline_events` | `id` | `retailer_id -> retailers(id)` | Append-only retailer lifecycle events. |
| 7 | `categories` | `id` | — | Trilingual product categories (`ON DELETE RESTRICT` from `products`). |
| 8 | `products` | `id` | `category_id -> categories(id)` | Dairy SKUs (`wholesale_price NUMERIC(10,2)`, `minimum_quantity`, `quantity_increment`; `stock_in_crates` is **advisory-only**). |
| 9 | `ordering_schedules` | `id` | `updated_by -> profiles(id)` | Automated recurring ordering hours (`Asia/Kolkata`) & weekdays. |
| 10 | `ordering_schedule_exceptions` | `id` | `schedule_id -> ordering_schedules(id)` | Holiday/maintenance closure dates. |
| 11 | `orders` | `id` | `retailer_id -> retailers(id)` | Root order with decoupled `order_status`, `payment_status`, `delivery_status`, `amount_paid`, and `delivery_address_snapshot`. |
| 12 | `order_items` | `id` | `order_id -> orders(id)`, `product_id -> products(id)` | Immutable snapshots of product name, pack size, unit price, and line total. |
| 13 | `order_status_history` | `id` | `order_id -> orders(id)` | Append-only history across `ORDER`, `PAYMENT`, and `DELIVERY`. |
| 14 | `payments` | `id` | `order_id -> orders(id)` (1:1), `retailer_id -> retailers(id)` | Order-level payment summary synchronized from `payment_transactions`. |
| 15 | `payment_transactions` | `id` | `payment_id -> payments(id)`, `order_id -> orders(id)`, `retailer_id -> retailers(id)` | Append-only immutable ledger of individual payments & refunds (`uq_payment_tx_receipt_number`, `uq_payment_tx_provider_id`). |
| 16 | `payment_webhook_events` | `id` | — | Razorpay webhook idempotency ledger (`event_id` unique). |
| 17 | `deliveries` | `id` | `order_id -> orders(id)` (1:1), `retailer_id -> retailers(id)` | ADR-013 simplified dispatch (`driver_name`, `driver_phone`, `common_van_info`). |
| 18 | `delivery_status_history` | `id` | `delivery_id -> deliveries(id)` | Append-only delivery progression log. |
| 19 | `invoices` | `id` | `order_id -> orders(id)` (1:1), `retailer_id -> retailers(id)` | Non-GST Commercial Invoice (`balance_due` generated column). |
| 20 | `invoice_items` | `id` | `invoice_id -> invoices(id)`, `product_id -> products(id)` | Immutable invoice line snapshots. |
| 21 | `notifications` | `id` | `recipient_user_id -> profiles(id)` | Trilingual in-app notifications (`RETAILER` & `ADMIN`). |
| 22 | `business_settings` | `id` (`CHECK id = 1`) | `updated_by -> profiles(id)` | Singleton supplier config (pre-launch placeholders must be populated by business owner). |
| 23 | `audit_logs` | `id` | `actor_user_id -> profiles(id)` | Canonical hash-chained (`previous_hash`, `tamper_seal_hash`), append-only security log. |
| 24 | `device_tokens` | `id` | `user_id -> profiles(id)` | FCM device token registration, platform, and active state. |

---

## 3. Reporting Views (4 — `security_invoker = TRUE`)
1. `v_admin_dashboard_kpis` — Today's orders, pending/partial COD balance, unassigned deliveries, pending approvals, MTD revenue.
2. `v_retailer_360_summary` — Per-retailer order counts, billed value, net `amount_paid`, and `outstanding_balance`.
3. `v_daily_revenue_summary` — Daily gross billed, collected revenue, and pending COD in `Asia/Kolkata`.
4. `v_top_products_summary` — SKU-level units, crates, and revenue across non-cancelled orders.
