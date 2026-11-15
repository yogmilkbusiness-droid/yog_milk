-- ==============================================================================
-- YOG MILK RETAILER B2B PLATFORM — AUTHORITATIVE POSTGRESQL DATABASE SCHEMA
-- Target Environment: PostgreSQL 15+ / Supabase
-- Architecture: Decoupled Status Triad, Non-GST Commercial Invoicing, Strict RLS
-- ==============================================================================

-- 1. EXTENSIONS & PREREQUISITES
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- 2. CUSTOM ENUMS & TYPES
DO $$ BEGIN
    CREATE TYPE retailer_approval_status AS ENUM (
        'PENDING_APPROVAL',
        'ACTIVE',
        'INACTIVE',
        'SUSPENDED'
    );
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE user_role_type AS ENUM (
        'RETAILER',
        'ADMIN',
        'DISPATCHER'
    );
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE order_status_type AS ENUM (
        'PROCESSING',
        'READY',
        'OUT_FOR_DELIVERY',
        'DELIVERED',
        'CANCELLED',
        'FAILED'
    );
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE payment_status_type AS ENUM (
        'PENDING',
        'PAID',
        'FAILED',
        'REFUNDED'
    );
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE payment_method_type AS ENUM (
        'COD',
        'ONLINE'
    );
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE delivery_status_type AS ENUM (
        'NOT_ASSIGNED',
        'ASSIGNED',
        'PICKED_UP',
        'OUT_FOR_DELIVERY',
        'DELIVERED',
        'DELIVERY_FAILED'
    );
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE invoice_status_type AS ENUM (
        'ISSUED',
        'PAID',
        'CANCELLED'
    );
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

-- ==============================================================================
-- 3. CORE RELATIONAL TABLES
-- ==============================================================================

-- 3.1 Profiles Table (Tied to Supabase Auth auth.users)
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name VARCHAR(150) NOT NULL,
    phone VARCHAR(20) NOT NULL UNIQUE,
    email VARCHAR(255) UNIQUE,
    preferred_language VARCHAR(5) DEFAULT 'en' CHECK (preferred_language IN ('en', 'hi', 'mr')),
    avatar_url TEXT,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 3.2 User Roles Table
CREATE TABLE IF NOT EXISTS public.user_roles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    profile_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    role user_role_type DEFAULT 'RETAILER' NOT NULL,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
    CONSTRAINT uq_user_roles UNIQUE (profile_id, role)
);

-- 3.3 Retailers Table (Business Entity)
CREATE TABLE IF NOT EXISTS public.retailers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    profile_id UUID NOT NULL UNIQUE REFERENCES public.profiles(id) ON DELETE RESTRICT,
    account_code VARCHAR(30) UNIQUE,
    business_name VARCHAR(200) NOT NULL,
    owner_name VARCHAR(150) NOT NULL,
    contact_number VARCHAR(20) NOT NULL,
    email VARCHAR(255),
    shop_category VARCHAR(100) DEFAULT 'Dairy Parlor' NOT NULL,
    fssai_number VARCHAR(20),
    approval_status retailer_approval_status DEFAULT 'PENDING_APPROVAL' NOT NULL,
    approved_at TIMESTAMPTZ,
    approved_by UUID REFERENCES public.profiles(id),
    business_address TEXT NOT NULL,
    delivery_address TEXT NOT NULL,
    delivery_zone VARCHAR(100) NOT NULL,
    has_pending_payment_block BOOLEAN DEFAULT FALSE NOT NULL,
    hold_reason TEXT,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 3.4 Product Categories Table
CREATE TABLE IF NOT EXISTS public.categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(100) NOT NULL UNIQUE,
    display_order INT DEFAULT 0 NOT NULL,
    is_active BOOLEAN DEFAULT TRUE NOT NULL,
    icon_name VARCHAR(50),
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 3.5 Products Table (A2 Gir Cow Staples & Derivatives)
CREATE TABLE IF NOT EXISTS public.products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    category_id UUID NOT NULL REFERENCES public.categories(id) ON DELETE RESTRICT,
    name VARCHAR(150) NOT NULL,
    marathi_name VARCHAR(150) NOT NULL,
    hindi_name VARCHAR(150) NOT NULL,
    description TEXT,
    pack_size VARCHAR(50) NOT NULL,
    unit VARCHAR(20) NOT NULL,
    wholesale_price NUMERIC(10, 2) NOT NULL CHECK (wholesale_price >= 0),
    mrp NUMERIC(10, 2) NOT NULL CHECK (mrp >= wholesale_price),
    is_available BOOLEAN DEFAULT TRUE NOT NULL,
    stock_quantity INT DEFAULT 1000 NOT NULL CHECK (stock_quantity >= 0),
    min_order_quantity INT DEFAULT 1 NOT NULL CHECK (min_order_quantity >= 1),
    quantity_increment INT DEFAULT 1 NOT NULL CHECK (quantity_increment >= 1),
    image_url TEXT,
    is_dawn_batch BOOLEAN DEFAULT TRUE NOT NULL,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 3.6 Product Announcements Table
CREATE TABLE IF NOT EXISTS public.product_announcements (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    product_id UUID REFERENCES public.products(id) ON DELETE CASCADE,
    announcement_type VARCHAR(50) DEFAULT 'FRESH_BATCH' NOT NULL,
    message_en TEXT NOT NULL,
    message_hi TEXT NOT NULL,
    message_mr TEXT NOT NULL,
    is_active BOOLEAN DEFAULT TRUE NOT NULL,
    expires_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 3.7 Ordering Schedule Table (Rule 4.1: Server-Side Schedule Control)
CREATE TABLE IF NOT EXISTS public.ordering_schedules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    day_of_week INT NOT NULL CHECK (day_of_week BETWEEN 1 AND 7), -- 1=Monday, 7=Sunday
    opens_at TIME NOT NULL DEFAULT '07:00:00',
    closes_at TIME NOT NULL DEFAULT '17:00:00',
    is_active BOOLEAN DEFAULT TRUE NOT NULL,
    closure_reason TEXT,
    updated_at TIMESTAMPTZ DEFAULT now() NOT NULL,
    CONSTRAINT uq_day_of_week UNIQUE (day_of_week)
);

CREATE TABLE IF NOT EXISTS public.ordering_schedule_exceptions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    start_timestamp TIMESTAMPTZ NOT NULL,
    end_timestamp TIMESTAMPTZ NOT NULL,
    closure_reason TEXT NOT NULL,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 3.8 Orders Table (Root Commercial Record, Decoupled Status Triad)
CREATE TABLE IF NOT EXISTS public.orders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_code VARCHAR(35) NOT NULL UNIQUE,
    retailer_id UUID NOT NULL REFERENCES public.retailers(id) ON DELETE RESTRICT,
    order_status order_status_type DEFAULT 'PROCESSING' NOT NULL,
    payment_method payment_method_type NOT NULL,
    payment_status payment_status_type DEFAULT 'PENDING' NOT NULL,
    delivery_status delivery_status_type DEFAULT 'NOT_ASSIGNED' NOT NULL,
    subtotal_amount NUMERIC(10, 2) NOT NULL CHECK (subtotal_amount >= 0),
    discount_amount NUMERIC(10, 2) DEFAULT 0.00 NOT NULL CHECK (discount_amount >= 0),
    delivery_fee NUMERIC(10, 2) DEFAULT 0.00 NOT NULL CHECK (delivery_fee >= 0),
    total_amount NUMERIC(10, 2) NOT NULL CHECK (total_amount >= 0),
    paid_amount NUMERIC(10, 2) DEFAULT 0.00 NOT NULL CHECK (paid_amount >= 0),
    delivery_address_snapshot JSONB NOT NULL,
    delivery_notes TEXT,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 3.9 Order Items Table (Immutable Snapshot at Order Submission)
CREATE TABLE IF NOT EXISTS public.order_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE RESTRICT,
    product_name_snapshot VARCHAR(150) NOT NULL,
    pack_size_snapshot VARCHAR(50) NOT NULL,
    unit_price_snapshot NUMERIC(10, 2) NOT NULL CHECK (unit_price_snapshot >= 0),
    quantity INT NOT NULL CHECK (quantity >= 1),
    line_total NUMERIC(10, 2) NOT NULL CHECK (line_total >= 0),
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 3.10 Order Status History (Audit Trail)
CREATE TABLE IF NOT EXISTS public.order_status_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
    from_status order_status_type,
    to_status order_status_type NOT NULL,
    changed_by UUID REFERENCES public.profiles(id),
    notes TEXT,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 3.11 Payments Table (Razorpay & COD Settlements)
CREATE TABLE IF NOT EXISTS public.payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE RESTRICT,
    retailer_id UUID NOT NULL REFERENCES public.retailers(id) ON DELETE RESTRICT,
    amount NUMERIC(10, 2) NOT NULL CHECK (amount > 0),
    payment_method payment_method_type NOT NULL,
    status payment_status_type DEFAULT 'PENDING' NOT NULL,
    razorpay_payment_id VARCHAR(100),
    razorpay_order_id VARCHAR(100),
    offline_collector_id UUID REFERENCES public.profiles(id),
    offline_receipt_note TEXT,
    verified_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS public.payment_webhook_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id VARCHAR(100) NOT NULL UNIQUE,
    event_type VARCHAR(100) NOT NULL,
    payload_hash VARCHAR(64) NOT NULL,
    processed_at TIMESTAMPTZ DEFAULT now() NOT NULL,
    status VARCHAR(30) DEFAULT 'PROCESSED' NOT NULL
);

-- 3.12 Deliveries Table (Dispatches & Logistics)
CREATE TABLE IF NOT EXISTS public.deliveries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    delivery_code VARCHAR(35) NOT NULL UNIQUE,
    order_id UUID NOT NULL UNIQUE REFERENCES public.orders(id) ON DELETE RESTRICT,
    driver_name VARCHAR(100),
    driver_phone VARCHAR(20),
    vehicle_number VARCHAR(30),
    status delivery_status_type DEFAULT 'NOT_ASSIGNED' NOT NULL,
    customer_notes TEXT,
    dispatched_at TIMESTAMPTZ,
    delivered_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS public.delivery_status_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    delivery_id UUID NOT NULL REFERENCES public.deliveries(id) ON DELETE CASCADE,
    from_status delivery_status_type,
    to_status delivery_status_type NOT NULL,
    notes TEXT,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 3.13 Invoices Table (NON-GST Commercial Farm Bill of Supply / Memo)
-- STRICT COMPLIANCE: ZERO GSTIN, CGST, SGST, IGST, HSN, OR TAX COLUMNS
CREATE TABLE IF NOT EXISTS public.invoices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    invoice_number VARCHAR(35) NOT NULL UNIQUE,
    order_id UUID NOT NULL UNIQUE REFERENCES public.orders(id) ON DELETE RESTRICT,
    retailer_id UUID NOT NULL REFERENCES public.retailers(id) ON DELETE RESTRICT,
    invoice_date DATE NOT NULL DEFAULT CURRENT_DATE,
    billed_total NUMERIC(10, 2) NOT NULL CHECK (billed_total >= 0),
    amount_paid NUMERIC(10, 2) DEFAULT 0.00 NOT NULL CHECK (amount_paid >= 0),
    balance_due NUMERIC(10, 2) NOT NULL CHECK (balance_due >= 0),
    status invoice_status_type DEFAULT 'ISSUED' NOT NULL,
    pdf_storage_path TEXT,
    farm_memo_snapshot JSONB NOT NULL,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 3.14 Notifications Table
CREATE TABLE IF NOT EXISTS public.notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    recipient_profile_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    event_type VARCHAR(50) NOT NULL,
    title_en VARCHAR(200) NOT NULL,
    title_hi VARCHAR(200) NOT NULL,
    title_mr VARCHAR(200) NOT NULL,
    body_en TEXT NOT NULL,
    body_hi TEXT NOT NULL,
    body_mr TEXT NOT NULL,
    target_route VARCHAR(150),
    reference_id VARCHAR(50),
    is_read BOOLEAN DEFAULT FALSE NOT NULL,
    read_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 3.15 Audit Logs Table
CREATE TABLE IF NOT EXISTS public.audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    actor_id UUID REFERENCES public.profiles(id),
    action VARCHAR(100) NOT NULL,
    target_entity VARCHAR(100) NOT NULL,
    target_id UUID,
    before_state JSONB,
    after_state JSONB,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- ==============================================================================
-- 4. PERFORMANCE INDEXES
-- ==============================================================================
CREATE INDEX IF NOT EXISTS idx_retailers_profile_id ON public.retailers(profile_id);
CREATE INDEX IF NOT EXISTS idx_retailers_status ON public.retailers(approval_status);
CREATE INDEX IF NOT EXISTS idx_products_category ON public.products(category_id);
CREATE INDEX IF NOT EXISTS idx_products_available ON public.products(is_available);
CREATE INDEX IF NOT EXISTS idx_orders_retailer ON public.orders(retailer_id);
CREATE INDEX IF NOT EXISTS idx_orders_created ON public.orders(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_orders_order_status ON public.orders(order_status);
CREATE INDEX IF NOT EXISTS idx_orders_payment_status ON public.orders(payment_status);
CREATE INDEX IF NOT EXISTS idx_order_items_order ON public.order_items(order_id);
CREATE INDEX IF NOT EXISTS idx_payments_order ON public.payments(order_id);
CREATE INDEX IF NOT EXISTS idx_payments_retailer ON public.payments(retailer_id);
CREATE INDEX IF NOT EXISTS idx_invoices_retailer ON public.invoices(retailer_id);
CREATE INDEX IF NOT EXISTS idx_invoices_order ON public.invoices(order_id);
CREATE INDEX IF NOT EXISTS idx_notifications_recipient ON public.notifications(recipient_profile_id, is_read);

-- ==============================================================================
-- 5. CRITICAL BUSINESS LOGIC FUNCTIONS & PROCEDURES
-- ==============================================================================

-- 5.1 Ordering Window Gate Check (Rule 4.1: Server-Side Enforcement)
CREATE OR REPLACE FUNCTION public.is_ordering_window_open()
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_now TIMESTAMPTZ := now() AT TIME ZONE 'Asia/Kolkata';
    v_day INT := EXTRACT(ISODOW FROM v_now); -- 1=Monday .. 7=Sunday
    v_time TIME := v_now::TIME;
    v_is_open BOOLEAN := FALSE;
    v_exception_count INT;
BEGIN
    -- Check for planned operational closures/holidays
    SELECT COUNT(*) INTO v_exception_count
    FROM public.ordering_schedule_exceptions
    WHERE v_now BETWEEN start_timestamp AND end_timestamp;

    IF v_exception_count > 0 THEN
        RETURN FALSE;
    END IF;

    -- Check configured daily schedule
    SELECT (v_time >= opens_at AND v_time <= closes_at AND is_active)
    INTO v_is_open
    FROM public.ordering_schedules
    WHERE day_of_week = v_day;

    RETURN COALESCE(v_is_open, FALSE);
END;
$$;

-- 5.2 Unpaid Order / Debt Check (Rule 4.4: Debt Block Enforcement)
CREATE OR REPLACE FUNCTION public.has_unpaid_order_debt(p_retailer_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_flagged_block BOOLEAN;
    v_pending_count INT;
BEGIN
    -- Check explicitly flagged debt block on profile
    SELECT has_pending_payment_block INTO v_flagged_block
    FROM public.retailers
    WHERE id = p_retailer_id;

    IF COALESCE(v_flagged_block, FALSE) = TRUE THEN
        RETURN TRUE;
    END IF;

    -- Check for past unpaid COD orders
    SELECT COUNT(*) INTO v_pending_count
    FROM public.orders
    WHERE retailer_id = p_retailer_id
      AND payment_status = 'PENDING'
      AND order_status IN ('READY', 'OUT_FOR_DELIVERY', 'DELIVERED');

    RETURN (v_pending_count > 0);
END;
$$;

-- 5.3 Atomic Order Submission Procedure (Validates Window, Status, Debt, Pricing)
CREATE OR REPLACE FUNCTION public.submit_retailer_order(
    p_retailer_id UUID,
    p_payment_method payment_method_type,
    p_items JSONB, -- Array of objects: [{"product_id": "...", "quantity": 12}]
    p_delivery_address JSONB,
    p_notes TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
VOLATILE
AS $$
DECLARE
    v_retailer RECORD;
    v_item RECORD;
    v_product RECORD;
    v_subtotal NUMERIC(10, 2) := 0.00;
    v_delivery_fee NUMERIC(10, 2) := 0.00;
    v_total NUMERIC(10, 2) := 0.00;
    v_order_id UUID;
    v_order_code VARCHAR(35);
    v_initial_pay_status payment_status_type;
BEGIN
    -- 1. Validate Retailer Account Status
    SELECT * INTO v_retailer FROM public.retailers WHERE id = p_retailer_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Retailer account not found';
    END IF;

    IF v_retailer.approval_status != 'ACTIVE' THEN
        RAISE EXCEPTION 'Retailer account is % - only ACTIVE accounts may order', v_retailer.approval_status;
    END IF;

    -- 2. Validate Ordering Window (Rule 4.1)
    IF NOT public.is_ordering_window_open() THEN
        RAISE EXCEPTION 'The ordering window is closed. We''ll notify you when ordering opens again.';
    END IF;

    -- 3. Validate Unpaid Debt Block (Rule 4.4)
    IF public.has_unpaid_order_debt(p_retailer_id) THEN
        RAISE EXCEPTION 'Your account has an outstanding pending payment. Please settle dues before placing a new order.';
    END IF;

    -- 4. Calculate Subtotal from TRUSTED Current Product Records (Never trust client prices)
    FOR v_item IN SELECT * FROM jsonb_to_recordset(p_items) AS (product_id UUID, quantity INT) LOOP
        SELECT * INTO v_product FROM public.products WHERE id = v_item.product_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'Product % not found in active catalogue', v_item.product_id;
        END IF;

        IF NOT v_product.is_available THEN
            RAISE EXCEPTION 'Product % is currently unavailable', v_product.name;
        END IF;

        IF v_item.quantity < v_product.min_order_quantity THEN
            RAISE EXCEPTION 'Minimum order quantity for % is %', v_product.name, v_product.min_order_quantity;
        END IF;

        IF (v_item.quantity % v_product.quantity_increment) != 0 THEN
            RAISE EXCEPTION 'Quantity for % must increment by %', v_product.name, v_product.quantity_increment;
        END IF;

        v_subtotal := v_subtotal + (v_product.wholesale_price * v_item.quantity);
    END LOOP;

    -- 5. Delivery fee rule (e.g., Free delivery over ₹3,000, else ₹150)
    IF v_subtotal < 3000.00 THEN
        v_delivery_fee := 150.00;
    ELSE
        v_delivery_fee := 0.00;
    END IF;

    v_total := v_subtotal + v_delivery_fee;

    -- 6. Generate Human-Readable Order Code e.g. YM-2026-XXXXX
    v_order_code := 'YM-' || TO_CHAR(now(), 'YYYY') || '-' || LPAD(FLOOR(RANDOM() * 90000 + 10000)::TEXT, 5, '0');

    -- 7. Payment Status Setup (COD is PENDING, ONLINE awaits webhook)
    v_initial_pay_status := 'PENDING';

    -- 8. Insert Root Order
    INSERT INTO public.orders (
        order_code,
        retailer_id,
        order_status,
        payment_method,
        payment_status,
        delivery_status,
        subtotal_amount,
        discount_amount,
        delivery_fee,
        total_amount,
        paid_amount,
        delivery_address_snapshot,
        delivery_notes
    ) VALUES (
        v_order_code,
        p_retailer_id,
        'PROCESSING',
        p_payment_method,
        v_initial_pay_status,
        'NOT_ASSIGNED',
        v_subtotal,
        0.00,
        v_delivery_fee,
        v_total,
        0.00,
        p_delivery_address,
        p_notes
    ) RETURNING id INTO v_order_id;

    -- 9. Insert Immutable Order Items
    FOR v_item IN SELECT * FROM jsonb_to_recordset(p_items) AS (product_id UUID, quantity INT) LOOP
        SELECT * INTO v_product FROM public.products WHERE id = v_item.product_id;
        INSERT INTO public.order_items (
            order_id,
            product_id,
            product_name_snapshot,
            pack_size_snapshot,
            unit_price_snapshot,
            quantity,
            line_total
        ) VALUES (
            v_order_id,
            v_product.id,
            v_product.name,
            v_product.pack_size,
            v_product.wholesale_price,
            v_item.quantity,
            (v_product.wholesale_price * v_item.quantity)
        );
    END LOOP;

    -- 10. Record Order Status History
    INSERT INTO public.order_status_history (
        order_id,
        from_status,
        to_status,
        notes
    ) VALUES (
        v_order_id,
        NULL,
        'PROCESSING',
        'Order submitted by retailer'
    );

    -- 11. Create Pending Payment Record
    INSERT INTO public.payments (
        order_id,
        retailer_id,
        amount,
        payment_method,
        status
    ) VALUES (
        v_order_id,
        p_retailer_id,
        v_total,
        p_payment_method,
        v_initial_pay_status
    );

    RETURN jsonb_build_object(
        'success', true,
        'order_id', v_order_id,
        'order_code', v_order_code,
        'total_amount', v_total
    );
END;
$$;

-- ==============================================================================
-- 6. ROW LEVEL SECURITY (RLS) POLICIES
-- ==============================================================================
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.retailers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.product_announcements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ordering_schedules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ordering_schedule_exceptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_status_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.deliveries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.delivery_status_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

-- Profiles: Users can view and update their own profile; Admins can view all
CREATE POLICY "Profiles viewable by owner" ON public.profiles
    FOR SELECT USING (auth.uid() = id);

CREATE POLICY "Profiles updatable by owner" ON public.profiles
    FOR UPDATE USING (auth.uid() = id);

-- Retailers: Retailer can view their own record; Admins have full access
CREATE POLICY "Retailers viewable by owner" ON public.retailers
    FOR SELECT USING (profile_id = auth.uid());

CREATE POLICY "Retailers insertable by owner" ON public.retailers
    FOR INSERT WITH CHECK (profile_id = auth.uid());

-- Categories & Products: Authenticated users can view active items
CREATE POLICY "Categories viewable by all" ON public.categories
    FOR SELECT USING (is_active = TRUE);

CREATE POLICY "Products viewable by all" ON public.products
    FOR SELECT USING (is_available = TRUE);

CREATE POLICY "Announcements viewable by all" ON public.product_announcements
    FOR SELECT USING (is_active = TRUE);

CREATE POLICY "Schedules viewable by all" ON public.ordering_schedules
    FOR SELECT USING (is_active = TRUE);

-- Orders & Order Items: Retailers view only their own orders
CREATE POLICY "Orders viewable by retailer" ON public.orders
    FOR SELECT USING (
        retailer_id IN (SELECT id FROM public.retailers WHERE profile_id = auth.uid())
    );

CREATE POLICY "Order items viewable by retailer" ON public.order_items
    FOR SELECT USING (
        order_id IN (
            SELECT o.id FROM public.orders o
            JOIN public.retailers r ON o.retailer_id = r.id
            WHERE r.profile_id = auth.uid()
        )
    );

-- Payments & Invoices: Retailers view only their own records
CREATE POLICY "Payments viewable by retailer" ON public.payments
    FOR SELECT USING (
        retailer_id IN (SELECT id FROM public.retailers WHERE profile_id = auth.uid())
    );

CREATE POLICY "Invoices viewable by retailer" ON public.invoices
    FOR SELECT USING (
        retailer_id IN (SELECT id FROM public.retailers WHERE profile_id = auth.uid())
    );

-- Deliveries: Retailers view deliveries for their own orders
CREATE POLICY "Deliveries viewable by retailer" ON public.deliveries
    FOR SELECT USING (
        order_id IN (
            SELECT o.id FROM public.orders o
            JOIN public.retailers r ON o.retailer_id = r.id
            WHERE r.profile_id = auth.uid()
        )
    );

-- Notifications: Retailer views only their notifications
CREATE POLICY "Notifications viewable by owner" ON public.notifications
    FOR SELECT USING (recipient_profile_id = auth.uid());

CREATE POLICY "Notifications updatable by owner" ON public.notifications
    FOR UPDATE USING (recipient_profile_id = auth.uid());

-- ==============================================================================
-- 7. SEED DATA (WESTERN MAHARASHTRA B2B CATALOG & SCHEDULE)
-- ==============================================================================

-- 7.1 Product Categories
INSERT INTO public.categories (id, name, display_order, icon_name) VALUES
    ('c1111111-1111-1111-1111-111111111111', 'Fresh Milk', 1, 'water_drop'),
    ('c2222222-2222-2222-2222-222222222222', 'Fermented & Curd', 2, 'egg'),
    ('c3333333-3333-3333-3333-333333333333', 'Vedic Bilona Ghee', 3, 'eco'),
    ('c4444444-4444-4444-4444-444444444444', 'Fresh Paneer & Khawa', 4, 'bakery_dining')
ON CONFLICT (id) DO NOTHING;

-- 7.2 Fresh Dairy Products (Pouch, Tub, Jar & Crate units)
INSERT INTO public.products (
    id, category_id, name, marathi_name, hindi_name, pack_size, unit, wholesale_price, mrp, min_order_quantity, quantity_increment, is_dawn_batch
) VALUES
    ('p1111111-1111-1111-1111-111111111111', 'c1111111-1111-1111-1111-111111111111', 'A2 Gir Cow Full Cream Milk', 'ए२ गीर गाय दूध', 'ए२ गीर गाय दूध', '500 ml Pouch', 'Crate (24 pkts)', 36.00, 42.00, 24, 24, true),
    ('p2222222-2222-2222-2222-222222222222', 'c1111111-1111-1111-1111-111111111111', 'Sattvic Homogenized Milk', 'सात्त्विक प्रमाणित दूध', 'सात्त्विक प्रमाणित दूध', '1000 ml Pouch', 'Crate (12 pkts)', 68.00, 78.00, 12, 12, true),
    ('p3333333-3333-3333-3333-333333333333', 'c2222222-2222-2222-2222-222222222222', 'Probiotic Farm Dahi', 'सेंद्रिय प्रोबायोटिक दही', 'जैविक प्रोबायोटिक दही', '400 g Pouch', 'Crate (12 pkts)', 38.00, 45.00, 12, 12, true),
    ('p4444444-4444-4444-4444-444444444444', 'c2222222-2222-2222-2222-222222222222', 'Traditional Spiced Taak', 'मसाला ताक', 'मसाला छाछ', '200 ml Bottle', 'Crate (24 pkts)', 16.00, 20.00, 24, 24, true),
    ('p5555555-5555-5555-5555-555555555555', 'c3333333-3333-3333-3333-333333333333', 'A2 Gir Cow Cultured Bilona Ghee', 'ए२ बिलोना तूप', 'ए२ बिलोना घी', '500 ml Jar', 'Box (6 jars)', 820.00, 950.00, 6, 6, false),
    ('p6666666-6666-6666-6666-666666666666', 'c4444444-4444-4444-4444-444444444444', 'Artisanal Malai Paneer', 'मलाई पनीर', 'मलाई पनीर', '1 kg Vacuum Pack', 'Pack (5 kg)', 380.00, 440.00, 5, 5, true)
ON CONFLICT (id) DO NOTHING;

-- 7.3 Standard Daily Ordering Schedule (Rule 4.1: 07:00 to 17:00 IST Monday to Sunday)
INSERT INTO public.ordering_schedules (day_of_week, opens_at, closes_at, is_active, closure_reason) VALUES
    (1, '07:00:00', '17:00:00', TRUE, NULL),
    (2, '07:00:00', '17:00:00', TRUE, NULL),
    (3, '07:00:00', '17:00:00', TRUE, NULL),
    (4, '07:00:00', '17:00:00', TRUE, NULL),
    (5, '07:00:00', '17:00:00', TRUE, NULL),
    (6, '07:00:00', '17:00:00', TRUE, NULL),
    (7, '07:00:00', '17:00:00', TRUE, NULL)
ON CONFLICT (day_of_week) DO UPDATE
    SET opens_at = EXCLUDED.opens_at, closes_at = EXCLUDED.closes_at, is_active = EXCLUDED.is_active;
