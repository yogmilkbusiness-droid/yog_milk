# YOG MILK — Stage 5C: Complete Database Schema Specification
*PostgreSQL 15+ Table, Enum, Column, and Constraint Definitions*
*Date: 30 November 2026*

---

## 1. Custom Enum Types

```sql
CREATE TYPE app_language AS ENUM ('en', 'hi', 'mr');
CREATE TYPE admin_role AS ENUM ('SUPER_ADMIN', 'DISPATCH_COORDINATOR', 'ACCOUNTS_EXECUTIVE', 'WAREHOUSE_SUPERVISOR');
CREATE TYPE retailer_status AS ENUM ('WAITING_APPROVAL', 'APPROVED', 'SUSPENDED', 'BLOCKED', 'REJECTED', 'DEACTIVATED');
CREATE TYPE document_type AS ENUM ('FSSAI_LICENSE', 'SHOP_ESTABLISHMENT', 'IDENTITY_PROOF', 'STOREFRONT_PHOTO');
CREATE TYPE document_status AS ENUM ('PENDING_REVIEW', 'VERIFIED', 'REJECTED');
CREATE TYPE order_status AS ENUM ('PLACED', 'CONFIRMED', 'PROCESSING', 'READY_FOR_DELIVERY', 'OUT_FOR_DELIVERY', 'DELIVERED', 'CANCELLED', 'DELIVERY_FAILED');
CREATE TYPE payment_status AS ENUM ('PENDING', 'PROCESSING', 'PAID', 'FAILED', 'PARTIALLY_PAID', 'REFUNDED', 'VOIDED');
CREATE TYPE payment_method AS ENUM ('COD', 'ONLINE', 'UPI', 'BANK_TRANSFER');
CREATE TYPE delivery_status AS ENUM ('NOT_ASSIGNED', 'ASSIGNED', 'PICKED_UP', 'OUT_FOR_DELIVERY', 'DELIVERED', 'DELIVERY_FAILED', 'RETURNED');
CREATE TYPE invoice_status AS ENUM ('ISSUED', 'PAID', 'VOIDED');
CREATE TYPE notification_category AS ENUM ('ORDERS', 'DELIVERIES', 'PAYMENTS', 'SYSTEM', 'BROADCASTS');
CREATE TYPE notification_priority AS ENUM ('LOW', 'NORMAL', 'HIGH', 'URGENT');
```

---

## 2. Table Specifications (21 Tables)

### 2.1 `profiles`
- `id` `UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE`
- `full_name` `TEXT NOT NULL`
- `phone` `TEXT UNIQUE` (E.164 e.g. `+919822012345`)
- `email` `TEXT`
- `preferred_language` `app_language NOT NULL DEFAULT 'en'`
- `avatar_url` `TEXT`
- `created_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`
- `updated_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

### 2.2 `user_roles`
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `user_id` `UUID NOT NULL UNIQUE REFERENCES profiles(id) ON DELETE CASCADE`
- `role` `admin_role NOT NULL`
- `is_active` `BOOLEAN NOT NULL DEFAULT TRUE`
- `created_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`
- `updated_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

### 2.3 `retailers`
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `user_id` `UUID UNIQUE REFERENCES profiles(id) ON DELETE SET NULL`
- `account_code` `TEXT NOT NULL UNIQUE` (auto-generated `YM-ACC-NNNN`)
- `business_name` `TEXT NOT NULL`
- `owner_name` `TEXT NOT NULL`
- `phone` `TEXT NOT NULL UNIQUE`
- `email` `TEXT`
- `business_type` `TEXT NOT NULL DEFAULT 'Dairy Parlor'`
- `fssai_number` `TEXT`
- `shop_address` `TEXT NOT NULL`
- `city` `TEXT NOT NULL`
- `district` `TEXT`
- `state` `TEXT NOT NULL DEFAULT 'Maharashtra'`
- `pincode` `TEXT NOT NULL`
- `area` `TEXT NOT NULL`
- `delivery_address` `TEXT NOT NULL`
- `booth_number` `TEXT`
- `approval_status` `retailer_status NOT NULL DEFAULT 'WAITING_APPROVAL'`
- `hold_reason` `TEXT`
- `has_pending_payment_block` `BOOLEAN NOT NULL DEFAULT FALSE` (enforces Rule 4.4)
- `delivery_slot` `TEXT NOT NULL DEFAULT 'Dawn Slot (05:30 - 07:00 AM)'`
- `daily_milk_demand_liters` `NUMERIC(10,2) NOT NULL DEFAULT 0.00`
- `registered_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`
- `verified_at` `TIMESTAMPTZ`
- `verified_by` `UUID REFERENCES profiles(id)`
- `created_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`
- `updated_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

### 2.4 `retailer_addresses`
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `retailer_id` `UUID NOT NULL REFERENCES retailers(id) ON DELETE CASCADE`
- `title` `TEXT NOT NULL`
- `business_name` `TEXT NOT NULL`
- `street` `TEXT NOT NULL`
- `area` `TEXT NOT NULL`
- `city` `TEXT NOT NULL`
- `pincode` `TEXT NOT NULL`
- `drop_instructions` `TEXT`
- `contact_person` `TEXT NOT NULL`
- `contact_phone` `TEXT NOT NULL`
- `is_default` `BOOLEAN NOT NULL DEFAULT FALSE`
- `created_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`
- `updated_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

### 2.5 `retailer_documents`
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `retailer_id` `UUID NOT NULL REFERENCES retailers(id) ON DELETE CASCADE`
- `title` `TEXT NOT NULL`
- `document_type` `document_type NOT NULL`
- `file_number` `TEXT`
- `storage_path` `TEXT`
- `status` `document_status NOT NULL DEFAULT 'PENDING_REVIEW'`
- `verified_at` `TIMESTAMPTZ`
- `verified_by` `UUID REFERENCES profiles(id)`
- `created_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

### 2.6 `retailer_timeline_events`
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `retailer_id` `UUID NOT NULL REFERENCES retailers(id) ON DELETE CASCADE`
- `title` `TEXT NOT NULL`
- `description` `TEXT NOT NULL`
- `actor_id` `UUID REFERENCES profiles(id)`
- `actor_name` `TEXT NOT NULL`
- `actor_role` `TEXT NOT NULL`
- `category` `TEXT NOT NULL` (`ONBOARDING`, `VERIFICATION`, `ORDER`, `PAYMENT`, `SECURITY`, `DELIVERY`)
- `created_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

### 2.7 `categories`
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `slug` `TEXT NOT NULL UNIQUE`
- `name_en` `TEXT NOT NULL`
- `name_hi` `TEXT`
- `name_mr` `TEXT`
- `description` `TEXT`
- `display_order` `INTEGER NOT NULL DEFAULT 0`
- `is_visible` `BOOLEAN NOT NULL DEFAULT TRUE`
- `created_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`
- `updated_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

### 2.8 `products`
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `sku` `TEXT NOT NULL UNIQUE`
- `category_id` `UUID NOT NULL REFERENCES categories(id) ON DELETE RESTRICT`
- `name_en` `TEXT NOT NULL`
- `name_hi` `TEXT`
- `name_mr` `TEXT`
- `description_en` `TEXT NOT NULL DEFAULT ''`
- `description_hi` `TEXT`
- `description_mr` `TEXT`
- `pack_size` `TEXT NOT NULL`
- `unit` `TEXT NOT NULL`
- `units_per_crate` `INTEGER NOT NULL CHECK (units_per_crate > 0)`
- `wholesale_price` `NUMERIC(10,2) NOT NULL CHECK (wholesale_price >= 0)`
- `minimum_quantity` `INTEGER NOT NULL DEFAULT 1 CHECK (minimum_quantity > 0)`
- `quantity_increment` `INTEGER NOT NULL DEFAULT 1 CHECK (quantity_increment > 0)`
- `fat_percentage` `NUMERIC(4,2)`
- `snf_percentage` `NUMERIC(4,2)`
- `stock_in_crates` `INTEGER NOT NULL DEFAULT 0 CHECK (stock_in_crates >= 0)`
- `batch_code` `TEXT`
- `storage_condition` `TEXT`
- `image_url` `TEXT`
- `is_available` `BOOLEAN NOT NULL DEFAULT TRUE`
- `is_active` `BOOLEAN NOT NULL DEFAULT TRUE`
- `sort_order` `INTEGER NOT NULL DEFAULT 0`
- `created_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`
- `updated_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

### 2.9 `ordering_schedules`
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `timezone` `TEXT NOT NULL DEFAULT 'Asia/Kolkata'`
- `open_time` `TIME NOT NULL DEFAULT '07:00:00'`
- `close_time` `TIME NOT NULL DEFAULT '17:00:00'`
- `operating_days` `INTEGER[] NOT NULL DEFAULT '{1,2,3,4,5,6}'` (ISO 1=Mon..7=Sun)
- `weekly_days` `JSONB NOT NULL DEFAULT '[]'::jsonb`
- `cutoff_buffer_minutes` `INTEGER NOT NULL DEFAULT 30`
- `next_dawn_dispatch_slot` `TEXT NOT NULL DEFAULT '05:00 AM - 08:00 AM'`
- `updated_by` `UUID REFERENCES profiles(id)`
- `updated_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

### 2.10 `ordering_schedule_exceptions`
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `schedule_id` `UUID NOT NULL REFERENCES ordering_schedules(id) ON DELETE CASCADE`
- `exception_date` `DATE NOT NULL UNIQUE`
- `name` `TEXT NOT NULL`
- `reason` `TEXT NOT NULL`
- `closure_type` `TEXT NOT NULL DEFAULT 'HOLIDAY'`
- `created_by` `UUID REFERENCES profiles(id)`
- `created_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

### 2.11 `orders`
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `order_code` `TEXT NOT NULL UNIQUE` (`YM-YYYY-NNNNNN`)
- `retailer_id` `UUID NOT NULL REFERENCES retailers(id) ON DELETE RESTRICT`
- `order_status` `order_status NOT NULL DEFAULT 'PLACED'`
- `payment_status` `payment_status NOT NULL DEFAULT 'PENDING'`
- `delivery_status` `delivery_status NOT NULL DEFAULT 'NOT_ASSIGNED'`
- `payment_method` `payment_method NOT NULL`
- `subtotal` `NUMERIC(10,2) NOT NULL CHECK (subtotal >= 0)`
- `delivery_charge` `NUMERIC(10,2) NOT NULL DEFAULT 0.00 CHECK (delivery_charge >= 0)`
- `total_payable` `NUMERIC(10,2) NOT NULL CHECK (total_payable >= 0)`
- `delivery_address` `TEXT NOT NULL`
- `delivery_address_snapshot` `JSONB NOT NULL`
- `scheduled_slot` `TEXT NOT NULL DEFAULT 'Dawn 05:30 - 07:00 AM'`
- `special_instructions` `TEXT`
- `cancellation_reason` `TEXT`
- `placed_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`
- `delivered_at` `TIMESTAMPTZ`
- `created_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`
- `updated_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

### 2.12 `order_items`
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `order_id` `UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE`
- `product_id` `UUID NOT NULL REFERENCES products(id) ON DELETE RESTRICT`
- `product_name_snapshot` `TEXT NOT NULL`
- `pack_size_snapshot` `TEXT NOT NULL`
- `quantity` `INTEGER NOT NULL CHECK (quantity > 0)`
- `crate_count` `INTEGER NOT NULL CHECK (crate_count > 0)`
- `unit_price_snapshot` `NUMERIC(10,2) NOT NULL CHECK (unit_price_snapshot >= 0)`
- `line_total` `NUMERIC(10,2) NOT NULL CHECK (line_total >= 0)`
- `fat_percentage_snapshot` `NUMERIC(4,2)`
- `snf_percentage_snapshot` `NUMERIC(4,2)`

### 2.13 `order_status_history`
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `order_id` `UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE`
- `status_type` `TEXT NOT NULL CHECK (status_type IN ('ORDER', 'PAYMENT', 'DELIVERY'))`
- `from_status` `TEXT`
- `to_status` `TEXT NOT NULL`
- `title` `TEXT NOT NULL`
- `description` `TEXT NOT NULL`
- `notes` `TEXT`
- `actor_id` `UUID REFERENCES profiles(id)`
- `actor_name` `TEXT NOT NULL`
- `created_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

### 2.14 `payments`
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `payment_code` `TEXT NOT NULL UNIQUE` (`PAY-YYYY-NNNNNN`)
- `order_id` `UUID NOT NULL REFERENCES orders(id) ON DELETE RESTRICT`
- `retailer_id` `UUID NOT NULL REFERENCES retailers(id) ON DELETE RESTRICT`
- `amount` `NUMERIC(10,2) NOT NULL CHECK (amount > 0)`
- `amount_received` `NUMERIC(10,2) NOT NULL DEFAULT 0.00 CHECK (amount_received >= 0)`
- `payment_method` `payment_method NOT NULL`
- `payment_status` `payment_status NOT NULL DEFAULT 'PENDING'`
- `provider_order_id` `TEXT` (Razorpay Order ID)
- `provider_payment_id` `TEXT` (Razorpay Payment ID)
- `receipt_number` `TEXT` (Admin COD physical voucher slip)
- `receipt_image_path` `TEXT`
- `recorded_by_admin_id` `UUID REFERENCES profiles(id)`
- `recorded_by_admin_name` `TEXT`
- `failure_reason` `TEXT`
- `notes` `TEXT`
- `verified_at` `TIMESTAMPTZ`
- `created_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`
- `updated_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

### 2.15 `payment_webhook_events`
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `event_id` `TEXT NOT NULL UNIQUE`
- `event_type` `TEXT NOT NULL`
- `payload_hash` `TEXT NOT NULL`
- `status` `TEXT NOT NULL DEFAULT 'PROCESSED'`
- `processed_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

### 2.16 `deliveries` (ADR-013 Simplified)
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `delivery_code` `TEXT NOT NULL UNIQUE` (`YMD-YYYY-NNNNNN`)
- `order_id` `UUID NOT NULL UNIQUE REFERENCES orders(id) ON DELETE CASCADE`
- `retailer_id` `UUID NOT NULL REFERENCES retailers(id) ON DELETE RESTRICT`
- `driver_name` `TEXT`
- `driver_phone` `TEXT`
- `common_van_info` `TEXT NOT NULL DEFAULT 'Yog Milk Delivery Van'`
- `delivery_status` `delivery_status NOT NULL DEFAULT 'NOT_ASSIGNED'`
- `scheduled_slot` `TEXT NOT NULL DEFAULT 'Dawn 05:30 - 07:00 AM'`
- `dispatched_at` `TIMESTAMPTZ`
- `delivered_at` `TIMESTAMPTZ`
- `failure_reason` `TEXT`
- `follow_up_action` `TEXT`
- `dispatch_notes` `TEXT`
- `created_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`
- `updated_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

### 2.17 `delivery_status_history`
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `delivery_id` `UUID NOT NULL REFERENCES deliveries(id) ON DELETE CASCADE`
- `from_status` `delivery_status`
- `to_status` `delivery_status NOT NULL`
- `title` `TEXT NOT NULL`
- `description` `TEXT NOT NULL`
- `note` `TEXT`
- `actor_id` `UUID REFERENCES profiles(id)`
- `actor_name` `TEXT NOT NULL`
- `created_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

### 2.18 `invoices` (Non-GST Commercial Invoice — Rule 4.5)
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `invoice_number` `TEXT NOT NULL UNIQUE` (`INV-YYYY-NNNNNN`)
- `order_id` `UUID NOT NULL UNIQUE REFERENCES orders(id) ON DELETE RESTRICT`
- `retailer_id` `UUID NOT NULL REFERENCES retailers(id) ON DELETE RESTRICT`
- `invoice_date` `DATE NOT NULL DEFAULT CURRENT_DATE`
- `supplier_snapshot` `JSONB NOT NULL`
- `retailer_snapshot` `JSONB NOT NULL`
- `subtotal` `NUMERIC(10,2) NOT NULL`
- `delivery_fee` `NUMERIC(10,2) NOT NULL DEFAULT 0.00`
- `total_payable` `NUMERIC(10,2) NOT NULL`
- `amount_received` `NUMERIC(10,2) NOT NULL DEFAULT 0.00`
- `balance_due` `NUMERIC(10,2) GENERATED ALWAYS AS (GREATEST(total_payable - amount_received, 0.00)) STORED`
- `status` `invoice_status NOT NULL DEFAULT 'ISSUED'`
- `is_gst_exempt` `BOOLEAN NOT NULL DEFAULT TRUE CHECK (is_gst_exempt = TRUE)`
- `pdf_storage_path` `TEXT`
- `version` `TEXT NOT NULL DEFAULT 'v1 (Original)'`
- `created_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`
- `updated_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

### 2.19 `invoice_items`
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `invoice_id` `UUID NOT NULL REFERENCES invoices(id) ON DELETE CASCADE`
- `product_id` `UUID NOT NULL REFERENCES products(id) ON DELETE RESTRICT`
- `product_name` `TEXT NOT NULL`
- `pack_size` `TEXT NOT NULL`
- `quantity` `INTEGER NOT NULL`
- `crate_count` `INTEGER NOT NULL`
- `unit_price` `NUMERIC(10,2) NOT NULL`
- `line_total` `NUMERIC(10,2) NOT NULL`

### 2.20 `notifications`
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `recipient_user_id` `UUID REFERENCES profiles(id) ON DELETE CASCADE` (NULL for broadcast/admin-wide)
- `recipient_role` `TEXT NOT NULL DEFAULT 'RETAILER'` (`RETAILER`, `ADMIN`)
- `category` `notification_category NOT NULL DEFAULT 'SYSTEM'`
- `priority` `notification_priority NOT NULL DEFAULT 'NORMAL'`
- `event_type` `TEXT NOT NULL`
- `title_en` `TEXT NOT NULL`
- `title_hi` `TEXT`
- `title_mr` `TEXT`
- `body_en` `TEXT NOT NULL`
- `body_hi` `TEXT`
- `body_mr` `TEXT`
- `reference_id` `TEXT`
- `action_route` `TEXT`
- `is_read` `BOOLEAN NOT NULL DEFAULT FALSE`
- `read_at` `TIMESTAMPTZ`
- `created_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

### 2.21 `business_settings` & `audit_logs`
**`business_settings`** (Singleton row):
- `id` `INTEGER PRIMARY KEY DEFAULT 1 CHECK (id = 1)`
- `firm_name` `TEXT NOT NULL DEFAULT 'YOG MILK'`
- `legal_entity_name` `TEXT NOT NULL DEFAULT 'YOG MILK DAIRY PRODUCTS PVT. LTD.'`
- `fssai_license_number` `TEXT NOT NULL DEFAULT '11524022000189'`
- `central_hub_address` `TEXT NOT NULL`
- `operational_phone` `TEXT NOT NULL`
- `escalation_email` `TEXT NOT NULL`
- `invoice_subtitle` `TEXT NOT NULL DEFAULT 'Commercial Invoice / Delivery Memo'`
- `invoice_return_memo` `TEXT NOT NULL`
- `delivery_fee` `NUMERIC(10,2) NOT NULL DEFAULT 50.00`
- `free_delivery_threshold` `NUMERIC(10,2) NOT NULL DEFAULT 3000.00`
- `cod_max_order_amount` `NUMERIC(10,2) DEFAULT 10000.00`
- `strict_non_gst_compliance` `BOOLEAN NOT NULL DEFAULT TRUE`
- `updated_by` `UUID REFERENCES profiles(id)`
- `updated_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`

**`audit_logs`** (Append-only):
- `id` `UUID PRIMARY KEY DEFAULT gen_random_uuid()`
- `actor_user_id` `UUID REFERENCES profiles(id)`
- `actor_name` `TEXT NOT NULL`
- `actor_role` `TEXT NOT NULL`
- `action_type` `TEXT NOT NULL`
- `action_label` `TEXT NOT NULL`
- `target_entity_type` `TEXT NOT NULL`
- `target_entity_id` `TEXT NOT NULL`
- `before_state` `JSONB`
- `after_state` `JSONB`
- `reason` `TEXT`
- `ip_address` `TEXT`
- `tamper_seal_hash` `TEXT NOT NULL`
- `created_at` `TIMESTAMPTZ NOT NULL DEFAULT NOW()`
