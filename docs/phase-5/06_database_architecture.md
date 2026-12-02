# YOG MILK — Stage 5C: PostgreSQL & Supabase Database Architecture
*Architectural Blueprint for Production Backend*
*Date: 30 November 2026 | Engine: PostgreSQL 15+ (Supabase)*

---

## 1. Architectural Principles

1. **Zero Credit & Zero GST Compliance:** Strictly excludes all credit tables/columns (ADR-002) and all GSTIN/HSN/CGST/SGST/IGST columns (ADR-010).
2. **Server-Side Financial Authority:** Clients never dictate prices, totals, or payment statuses. `place_retailer_order()` reads authoritative `wholesale_price` from `products`, computes totals in `NUMERIC(10,2)`, and enforces Rule 4.1 (Schedule Gate) and Rule 4.4 (Pending Payment Block) inside an ACID transaction.
3. **Immutable Commercial Snapshotting:** `order_items`, `invoice_items`, and `orders.delivery_address_snapshot` freeze product names, pack sizes, prices, and addresses at order time so future catalog or profile edits never mutate historical accounting.
4. **Decoupled Status Triad:** `orders` maintains `order_status`, `payment_status`, and `delivery_status` independently, backed by `order_status_history` and `delivery_status_history`.
5. **Simplified Delivery (ADR-013):** `deliveries` stores only `driver_name`, `driver_phone`, `common_van_info`, and status lifecycle—no route or fleet tables.
6. **Defense-in-Depth Security (RLS):** Every table enables PostgreSQL Row Level Security (`ENABLE ROW LEVEL SECURITY`). Retailers can only read/write their own scoped data; Staff permissions are evaluated via `user_roles` helper functions (`SECURITY DEFINER`).
7. **Append-Only Auditability:** `audit_logs`, `order_status_history`, and `delivery_status_history` block `UPDATE` and `DELETE` via database triggers.

---

## 2. Logical Module Breakdown

| Module | Tables | Purpose |
|---|---|---|
| **1. Identity & RBAC** | `profiles`, `user_roles` | Links `auth.users` (Phone+OTP for retailers, Email/Password for admin staff) to roles and preferred language (`en`, `hi`, `mr`). |
| **2. Retailers 360°** | `retailers`, `retailer_addresses`, `retailer_documents`, `retailer_timeline_events` | Shop onboarding, KYC documents, multiple delivery drop points, and lifecycle status (`WAITING_APPROVAL` → `APPROVED` / `SUSPENDED` / `BLOCKED` / `REJECTED` / `DEACTIVATED`). |
| **3. Catalog & Pricing** | `categories`, `products` | Trilingual dairy categories & SKUs with crate sizes, FAT/SNF specs, availability, and wholesale pricing. |
| **4. Ordering Schedule** | `ordering_schedules`, `ordering_schedule_exceptions` | Automated time-window gate in `Asia/Kolkata` + holiday closures (no manual master switch). |
| **5. Orders & Line Items** | `orders`, `order_items`, `order_status_history` | Commercial orders, immutable line-item snapshots, and unified status history. |
| **6. Payments & Webhooks** | `payments`, `payment_webhook_events` | COD & Razorpay payment records, admin manual COD receipt recording, and webhook idempotency. |
| **7. Deliveries (ADR-013)** | `deliveries`, `delivery_status_history` | 1-to-1 dispatch records with `driver_name`, `driver_phone`, `common_van_info`, and status progression. |
| **8. Non-GST Invoicing** | `invoices`, `invoice_items` | Commercial Invoices / Delivery Memos with sequential numbers and Storage PDF paths. |
| **9. Comms, Config & Audit** | `notifications`, `business_settings`, `audit_logs` | Trilingual notifications, supplier/FSSAI settings, and tamper-evident append-only audit log. |

---

## 3. Supabase Storage Buckets

| Bucket Name | Access | Purpose |
|---|---|---|
| `product-images` | Public Read / Admin Write | Dairy SKU imagery for catalog. |
| `retailer-documents` | Private (Owner + Admin Read/Write) | KYC documents (FSSAI certificate, storefront photo). |
| `invoices` | Private (Owner + Admin Read / System Write) | Generated Non-GST Commercial Invoice PDFs. |
| `payment-receipts` | Private (Admin Read/Write) | Optional physical COD deposit slip photos. |

---

## 4. Supabase Realtime Subscriptions

Tables enabled on the `supabase_realtime` publication:
- `ordering_schedules` & `ordering_schedule_exceptions` (instant UI gate updates on Retailer Home/Cart/Checkout)
- `retailers` (instant unlock when `approval_status` changes to `APPROVED` or `has_pending_payment_block` flips to `FALSE`)
- `orders` (live order queue in Admin & status tracking in Flutter)
- `deliveries` (live dispatch & driver assignment updates)
- `notifications` (instant badge count and inbox updates)
