-- ============================================================================
-- YOG MILK — Migration 01: Initial Schema (Enums, Sequences, 23 Core Tables)
-- ============================================================================
-- Governance Compliance:
--   - ADR-002: Zero credit tables, columns, or ledgers.
--   - ADR-010 / Rule 4.5: Non-GST commercial billing only (no tax/HSN columns).
--   - ADR-012: Phone + OTP auth for retailers; Email/Password for admin staff.
--   - ADR-013: Simplified delivery (driver_name, driver_phone, common_van_info).
--   - Decision 2: stock_in_crates is advisory-only for this release.
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA public;

-- ----------------------------------------------------------------------------
-- 1. Custom Enum Types (13 Enums)
-- ----------------------------------------------------------------------------
CREATE TYPE public.app_language AS ENUM ('en', 'hi', 'mr');

CREATE TYPE public.admin_role AS ENUM (
  'SUPER_ADMIN',
  'DISPATCH_COORDINATOR',
  'ACCOUNTS_EXECUTIVE',
  'WAREHOUSE_SUPERVISOR'
);

CREATE TYPE public.retailer_status AS ENUM (
  'WAITING_APPROVAL',
  'APPROVED',
  'SUSPENDED',
  'BLOCKED',
  'REJECTED',
  'DEACTIVATED'
);

CREATE TYPE public.document_type AS ENUM (
  'FSSAI_LICENSE',
  'SHOP_ESTABLISHMENT',
  'IDENTITY_PROOF',
  'STOREFRONT_PHOTO'
);

CREATE TYPE public.document_status AS ENUM (
  'PENDING_REVIEW',
  'VERIFIED',
  'REJECTED'
);

CREATE TYPE public.order_status AS ENUM (
  'PLACED',
  'CONFIRMED',
  'PROCESSING',
  'READY_FOR_DELIVERY',
  'OUT_FOR_DELIVERY',
  'DELIVERED',
  'CANCELLED',
  'DELIVERY_FAILED'
);

CREATE TYPE public.payment_status AS ENUM (
  'PENDING',
  'PROCESSING',
  'PAID',
  'FAILED',
  'PARTIALLY_PAID',
  'REFUNDED',
  'VOIDED'
);

CREATE TYPE public.payment_method AS ENUM (
  'COD',
  'ONLINE',
  'UPI',
  'BANK_TRANSFER'
);

CREATE TYPE public.payment_tx_type AS ENUM (
  'PAYMENT',
  'REFUND'
);

CREATE TYPE public.delivery_status AS ENUM (
  'NOT_ASSIGNED',
  'ASSIGNED',
  'PICKED_UP',
  'OUT_FOR_DELIVERY',
  'DELIVERED',
  'DELIVERY_FAILED',
  'RETURNED'
);

CREATE TYPE public.invoice_status AS ENUM (
  'ISSUED',
  'PAID',
  'VOIDED'
);

CREATE TYPE public.notification_category AS ENUM (
  'ORDERS',
  'DELIVERIES',
  'PAYMENTS',
  'SYSTEM',
  'BROADCASTS'
);

CREATE TYPE public.notification_priority AS ENUM (
  'LOW',
  'NORMAL',
  'HIGH',
  'URGENT'
);

-- ----------------------------------------------------------------------------
-- 2. Sequential Code Generators
-- ----------------------------------------------------------------------------
CREATE SEQUENCE IF NOT EXISTS public.seq_retailer_code START WITH 1000 INCREMENT BY 1;
CREATE SEQUENCE IF NOT EXISTS public.seq_order_code START WITH 10000 INCREMENT BY 1;
CREATE SEQUENCE IF NOT EXISTS public.seq_delivery_code START WITH 10000 INCREMENT BY 1;
CREATE SEQUENCE IF NOT EXISTS public.seq_invoice_number START WITH 2000 INCREMENT BY 1;
CREATE SEQUENCE IF NOT EXISTS public.seq_payment_code START WITH 10000 INCREMENT BY 1;

-- ----------------------------------------------------------------------------
-- 3. Identity & RBAC Tables
-- ----------------------------------------------------------------------------
CREATE TABLE public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL,
  phone TEXT UNIQUE,
  email TEXT,
  preferred_language public.app_language NOT NULL DEFAULT 'en',
  avatar_url TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.user_roles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL UNIQUE REFERENCES public.profiles(id) ON DELETE CASCADE,
  role public.admin_role NOT NULL,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 4. Retailers 360° Tables
-- ----------------------------------------------------------------------------
CREATE TABLE public.retailers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID UNIQUE REFERENCES public.profiles(id) ON DELETE SET NULL,
  account_code TEXT NOT NULL UNIQUE,
  business_name TEXT NOT NULL,
  owner_name TEXT NOT NULL,
  phone TEXT NOT NULL UNIQUE,
  email TEXT,
  business_type TEXT NOT NULL DEFAULT 'Dairy Parlor',
  fssai_number TEXT,
  shop_address TEXT NOT NULL,
  city TEXT NOT NULL,
  district TEXT,
  state TEXT NOT NULL DEFAULT 'Maharashtra',
  pincode TEXT NOT NULL,
  area TEXT NOT NULL,
  delivery_address TEXT NOT NULL,
  booth_number TEXT,
  approval_status public.retailer_status NOT NULL DEFAULT 'WAITING_APPROVAL',
  hold_reason TEXT,
  has_pending_payment_block BOOLEAN NOT NULL DEFAULT FALSE,
  delivery_slot TEXT NOT NULL DEFAULT 'Dawn Slot (05:30 - 07:00 AM)',
  daily_milk_demand_liters NUMERIC(10,2) NOT NULL DEFAULT 0.00 CHECK (daily_milk_demand_liters >= 0),
  registered_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  verified_at TIMESTAMPTZ,
  verified_by UUID REFERENCES public.profiles(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.retailer_addresses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  retailer_id UUID NOT NULL REFERENCES public.retailers(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  business_name TEXT NOT NULL,
  street TEXT NOT NULL,
  area TEXT NOT NULL,
  city TEXT NOT NULL,
  pincode TEXT NOT NULL,
  drop_instructions TEXT,
  contact_person TEXT NOT NULL,
  contact_phone TEXT NOT NULL,
  is_default BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.retailer_documents (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  retailer_id UUID NOT NULL REFERENCES public.retailers(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  document_type public.document_type NOT NULL,
  file_number TEXT,
  storage_path TEXT,
  status public.document_status NOT NULL DEFAULT 'PENDING_REVIEW',
  verified_at TIMESTAMPTZ,
  verified_by UUID REFERENCES public.profiles(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.retailer_timeline_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  retailer_id UUID NOT NULL REFERENCES public.retailers(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  description TEXT NOT NULL,
  actor_id UUID REFERENCES public.profiles(id),
  actor_name TEXT NOT NULL,
  actor_role TEXT NOT NULL,
  category TEXT NOT NULL CHECK (category IN ('ONBOARDING', 'VERIFICATION', 'ORDER', 'PAYMENT', 'SECURITY', 'DELIVERY')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 5. Catalog & Pricing Tables
-- ----------------------------------------------------------------------------
CREATE TABLE public.categories (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  slug TEXT NOT NULL UNIQUE,
  name_en TEXT NOT NULL,
  name_hi TEXT,
  name_mr TEXT,
  description TEXT,
  display_order INTEGER NOT NULL DEFAULT 0,
  is_visible BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.products (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  sku TEXT NOT NULL UNIQUE,
  category_id UUID NOT NULL REFERENCES public.categories(id) ON DELETE RESTRICT,
  name_en TEXT NOT NULL,
  name_hi TEXT,
  name_mr TEXT,
  description_en TEXT NOT NULL DEFAULT '',
  description_hi TEXT,
  description_mr TEXT,
  pack_size TEXT NOT NULL,
  unit TEXT NOT NULL,
  units_per_crate INTEGER NOT NULL CHECK (units_per_crate > 0),
  wholesale_price NUMERIC(10,2) NOT NULL CHECK (wholesale_price >= 0),
  minimum_quantity INTEGER NOT NULL DEFAULT 1 CHECK (minimum_quantity > 0),
  quantity_increment INTEGER NOT NULL DEFAULT 1 CHECK (quantity_increment > 0),
  fat_percentage NUMERIC(4,2) CHECK (fat_percentage >= 0 AND fat_percentage <= 100),
  snf_percentage NUMERIC(4,2) CHECK (snf_percentage >= 0 AND snf_percentage <= 100),
  -- Advisory-only for current release (Decision 2)
  stock_in_crates INTEGER NOT NULL DEFAULT 0 CHECK (stock_in_crates >= 0),
  batch_code TEXT,
  storage_condition TEXT,
  image_url TEXT,
  is_available BOOLEAN NOT NULL DEFAULT TRUE,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 6. Automated Ordering Schedule Tables (Rule 4.1)
-- ----------------------------------------------------------------------------
CREATE TABLE public.ordering_schedules (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  timezone TEXT NOT NULL DEFAULT 'Asia/Kolkata',
  open_time TIME NOT NULL DEFAULT '07:00:00',
  close_time TIME NOT NULL DEFAULT '17:00:00',
  operating_days INTEGER[] NOT NULL DEFAULT '{1,2,3,4,5,6}',
  weekly_days JSONB NOT NULL DEFAULT '[]'::jsonb,
  cutoff_buffer_minutes INTEGER NOT NULL DEFAULT 30 CHECK (cutoff_buffer_minutes >= 0),
  next_dawn_dispatch_slot TEXT NOT NULL DEFAULT '05:00 AM - 08:00 AM',
  updated_by UUID REFERENCES public.profiles(id),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT chk_open_before_close CHECK (open_time < close_time)
);

CREATE TABLE public.ordering_schedule_exceptions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  schedule_id UUID NOT NULL REFERENCES public.ordering_schedules(id) ON DELETE CASCADE,
  exception_date DATE NOT NULL UNIQUE,
  name TEXT NOT NULL,
  reason TEXT NOT NULL,
  closure_type TEXT NOT NULL DEFAULT 'HOLIDAY' CHECK (closure_type IN ('HOLIDAY', 'MAINTENANCE', 'SPECIAL_EVENT')),
  created_by UUID REFERENCES public.profiles(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 7. Orders, Line Items & Triad History (Rule 4.2)
-- ----------------------------------------------------------------------------
CREATE TABLE public.orders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_code TEXT NOT NULL UNIQUE,
  retailer_id UUID NOT NULL REFERENCES public.retailers(id) ON DELETE RESTRICT,
  order_status public.order_status NOT NULL DEFAULT 'PLACED',
  payment_status public.payment_status NOT NULL DEFAULT 'PENDING',
  delivery_status public.delivery_status NOT NULL DEFAULT 'NOT_ASSIGNED',
  payment_method public.payment_method NOT NULL,
  subtotal NUMERIC(10,2) NOT NULL CHECK (subtotal >= 0),
  delivery_charge NUMERIC(10,2) NOT NULL DEFAULT 0.00 CHECK (delivery_charge >= 0),
  total_payable NUMERIC(10,2) NOT NULL CHECK (total_payable >= 0),
  amount_paid NUMERIC(10,2) NOT NULL DEFAULT 0.00 CHECK (amount_paid >= 0 AND amount_paid <= total_payable),
  delivery_address TEXT NOT NULL,
  delivery_address_snapshot JSONB NOT NULL,
  scheduled_slot TEXT NOT NULL DEFAULT 'Dawn 05:30 - 07:00 AM',
  special_instructions TEXT,
  cancellation_reason TEXT,
  placed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  delivered_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT chk_order_total_math CHECK (total_payable = subtotal + delivery_charge)
);

CREATE TABLE public.order_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE RESTRICT,
  product_name_snapshot TEXT NOT NULL,
  pack_size_snapshot TEXT NOT NULL,
  quantity INTEGER NOT NULL CHECK (quantity > 0),
  crate_count INTEGER NOT NULL CHECK (crate_count > 0),
  unit_price_snapshot NUMERIC(10,2) NOT NULL CHECK (unit_price_snapshot >= 0),
  line_total NUMERIC(10,2) NOT NULL CHECK (line_total >= 0),
  fat_percentage_snapshot NUMERIC(4,2),
  snf_percentage_snapshot NUMERIC(4,2),
  CONSTRAINT chk_order_item_math CHECK (line_total = ROUND(quantity * unit_price_snapshot, 2))
);

CREATE TABLE public.order_status_history (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  status_type TEXT NOT NULL CHECK (status_type IN ('ORDER', 'PAYMENT', 'DELIVERY')),
  from_status TEXT,
  to_status TEXT NOT NULL,
  title TEXT NOT NULL,
  description TEXT NOT NULL,
  notes TEXT,
  actor_id UUID REFERENCES public.profiles(id),
  actor_name TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 8. Payments, Immutable Transactions & Webhooks (Rules 4.3, 4.4)
-- ----------------------------------------------------------------------------
CREATE TABLE public.payments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  payment_code TEXT NOT NULL UNIQUE,
  order_id UUID NOT NULL UNIQUE REFERENCES public.orders(id) ON DELETE RESTRICT,
  retailer_id UUID NOT NULL REFERENCES public.retailers(id) ON DELETE RESTRICT,
  amount NUMERIC(10,2) NOT NULL CHECK (amount > 0),
  amount_received NUMERIC(10,2) NOT NULL DEFAULT 0.00 CHECK (amount_received >= 0 AND amount_received <= amount),
  payment_method public.payment_method NOT NULL,
  payment_status public.payment_status NOT NULL DEFAULT 'PENDING',
  provider_order_id TEXT,
  provider_payment_id TEXT,
  receipt_number TEXT,
  receipt_image_path TEXT,
  recorded_by_admin_id UUID REFERENCES public.profiles(id),
  recorded_by_admin_name TEXT,
  failure_reason TEXT,
  notes TEXT,
  verified_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Immutable append-only ledger of individual payment & refund events
CREATE TABLE public.payment_transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  payment_id UUID NOT NULL REFERENCES public.payments(id) ON DELETE RESTRICT,
  order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE RESTRICT,
  retailer_id UUID NOT NULL REFERENCES public.retailers(id) ON DELETE RESTRICT,
  tx_type public.payment_tx_type NOT NULL DEFAULT 'PAYMENT',
  amount NUMERIC(10,2) NOT NULL CHECK (amount > 0),
  payment_method public.payment_method NOT NULL,
  tx_status public.payment_status NOT NULL CHECK (tx_status IN ('PAID', 'FAILED', 'REFUNDED')),
  receipt_number TEXT,
  provider_payment_id TEXT,
  recorded_by_admin_id UUID REFERENCES public.profiles(id),
  recorded_by_admin_name TEXT,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.payment_webhook_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  event_id TEXT NOT NULL UNIQUE,
  event_type TEXT NOT NULL,
  payload_hash TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'PROCESSED',
  processed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 9. Deliveries & Dispatch History (ADR-013 Simplified)
-- ----------------------------------------------------------------------------
CREATE TABLE public.deliveries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  delivery_code TEXT NOT NULL UNIQUE,
  order_id UUID NOT NULL UNIQUE REFERENCES public.orders(id) ON DELETE CASCADE,
  retailer_id UUID NOT NULL REFERENCES public.retailers(id) ON DELETE RESTRICT,
  driver_name TEXT,
  driver_phone TEXT,
  common_van_info TEXT NOT NULL DEFAULT 'Yog Milk Delivery Van',
  delivery_status public.delivery_status NOT NULL DEFAULT 'NOT_ASSIGNED',
  scheduled_slot TEXT NOT NULL DEFAULT 'Dawn 05:30 - 07:00 AM',
  dispatched_at TIMESTAMPTZ,
  delivered_at TIMESTAMPTZ,
  failure_reason TEXT,
  follow_up_action TEXT,
  dispatch_notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.delivery_status_history (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  delivery_id UUID NOT NULL REFERENCES public.deliveries(id) ON DELETE CASCADE,
  from_status public.delivery_status,
  to_status public.delivery_status NOT NULL,
  title TEXT NOT NULL,
  description TEXT NOT NULL,
  note TEXT,
  actor_id UUID REFERENCES public.profiles(id),
  actor_name TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 10. Non-GST Commercial Invoices (Rule 4.5)
-- ----------------------------------------------------------------------------
CREATE TABLE public.invoices (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  invoice_number TEXT NOT NULL UNIQUE,
  order_id UUID NOT NULL UNIQUE REFERENCES public.orders(id) ON DELETE RESTRICT,
  retailer_id UUID NOT NULL REFERENCES public.retailers(id) ON DELETE RESTRICT,
  invoice_date DATE NOT NULL DEFAULT CURRENT_DATE,
  supplier_snapshot JSONB NOT NULL,
  retailer_snapshot JSONB NOT NULL,
  subtotal NUMERIC(10,2) NOT NULL CHECK (subtotal >= 0),
  delivery_fee NUMERIC(10,2) NOT NULL DEFAULT 0.00 CHECK (delivery_fee >= 0),
  total_payable NUMERIC(10,2) NOT NULL CHECK (total_payable >= 0),
  amount_received NUMERIC(10,2) NOT NULL DEFAULT 0.00 CHECK (amount_received >= 0 AND amount_received <= total_payable),
  balance_due NUMERIC(10,2) GENERATED ALWAYS AS (GREATEST(total_payable - amount_received, 0.00)) STORED,
  status public.invoice_status NOT NULL DEFAULT 'ISSUED',
  is_gst_exempt BOOLEAN NOT NULL DEFAULT TRUE CHECK (is_gst_exempt = TRUE),
  pdf_storage_path TEXT,
  version TEXT NOT NULL DEFAULT 'v1 (Original)',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.invoice_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  invoice_id UUID NOT NULL REFERENCES public.invoices(id) ON DELETE CASCADE,
  product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE RESTRICT,
  product_name TEXT NOT NULL,
  pack_size TEXT NOT NULL,
  quantity INTEGER NOT NULL CHECK (quantity > 0),
  crate_count INTEGER NOT NULL CHECK (crate_count > 0),
  unit_price NUMERIC(10,2) NOT NULL CHECK (unit_price >= 0),
  line_total NUMERIC(10,2) NOT NULL CHECK (line_total >= 0)
);

-- ----------------------------------------------------------------------------
-- 11. Notifications, Settings & Hash-Chained Append-Only Audit Logs
-- ----------------------------------------------------------------------------
CREATE TABLE public.notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  recipient_user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  recipient_role TEXT NOT NULL DEFAULT 'RETAILER' CHECK (recipient_role IN ('RETAILER', 'ADMIN')),
  category public.notification_category NOT NULL DEFAULT 'SYSTEM',
  priority public.notification_priority NOT NULL DEFAULT 'NORMAL',
  event_type TEXT NOT NULL,
  title_en TEXT NOT NULL,
  title_hi TEXT,
  title_mr TEXT,
  body_en TEXT NOT NULL,
  body_hi TEXT,
  body_mr TEXT,
  reference_id TEXT,
  action_route TEXT,
  is_read BOOLEAN NOT NULL DEFAULT FALSE,
  read_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.business_settings (
  id INTEGER PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  firm_name TEXT NOT NULL DEFAULT 'YOG MILK',
  legal_entity_name TEXT NOT NULL DEFAULT 'YOG MILK DAIRY PRODUCTS PVT. LTD.',
  fssai_license_number TEXT NOT NULL DEFAULT '11524022000189',
  central_hub_address TEXT NOT NULL DEFAULT 'Yog Milk Gaushala & Dairy Farm, Survey No. 42, Devlali Agro Corridor, Pune, Maharashtra - 411038',
  operational_phone TEXT NOT NULL DEFAULT '+91 98201 54321',
  escalation_email TEXT NOT NULL DEFAULT 'care@yogmilk.in',
  invoice_subtitle TEXT NOT NULL DEFAULT 'Commercial Invoice / Delivery Memo',
  invoice_return_memo TEXT NOT NULL DEFAULT 'Pure agricultural dairy produce. Exempt from GST under current operations.',
  default_delivery_slot TEXT NOT NULL DEFAULT 'Dawn Slot (05:30 - 07:00 AM)',
  dawn_cutoff_buffer_minutes INTEGER NOT NULL DEFAULT 30,
  delivery_fee NUMERIC(10,2) NOT NULL DEFAULT 50.00 CHECK (delivery_fee >= 0),
  free_delivery_threshold NUMERIC(10,2) NOT NULL DEFAULT 3000.00 CHECK (free_delivery_threshold >= 0),
  cod_max_order_amount NUMERIC(10,2) DEFAULT 10000.00 CHECK (cod_max_order_amount IS NULL OR cod_max_order_amount > 0),
  strict_non_gst_compliance BOOLEAN NOT NULL DEFAULT TRUE CHECK (strict_non_gst_compliance = TRUE),
  updated_by UUID REFERENCES public.profiles(id),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  seq_num BIGSERIAL NOT NULL,
  actor_user_id UUID REFERENCES public.profiles(id),
  actor_name TEXT NOT NULL,
  actor_role TEXT NOT NULL,
  action_type TEXT NOT NULL,
  action_label TEXT NOT NULL,
  target_entity_type TEXT NOT NULL,
  target_entity_id TEXT NOT NULL,
  before_state JSONB,
  after_state JSONB,
  reason TEXT,
  ip_address TEXT,
  previous_hash TEXT NOT NULL DEFAULT 'GENESIS',
  tamper_seal_hash TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
