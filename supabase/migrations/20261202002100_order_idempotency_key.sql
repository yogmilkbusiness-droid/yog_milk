-- ============================================================================
-- YOG MILK — YM-021: Order Idempotency Key & Category Visibility Enforcement
-- Migration: 20261202002100_order_idempotency_key.sql
--
-- Purpose:
--   1. Add nullable `idempotency_key TEXT` to `public.orders` with a partial
--      unique index `(retailer_id, idempotency_key) WHERE idempotency_key IS NOT NULL`
--      to prevent duplicate orders on retries/double-taps.
--   2. Update `public.place_retailer_order` to accept `p_idempotency_key TEXT DEFAULT NULL`,
--      return existing order details on idempotent replay, and enforce that
--      ordered products belong to visible categories (`categories.is_visible = TRUE`).
-- ============================================================================

ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS idempotency_key TEXT;

CREATE UNIQUE INDEX IF NOT EXISTS uq_orders_retailer_idempotency_key
  ON public.orders (retailer_id, idempotency_key)
  WHERE idempotency_key IS NOT NULL;

DROP FUNCTION IF EXISTS public.place_retailer_order(JSONB, public.payment_method, UUID, TEXT);

CREATE OR REPLACE FUNCTION public.place_retailer_order(
  p_items JSONB,
  p_payment_method public.payment_method,
  p_address_id UUID DEFAULT NULL,
  p_special_instructions TEXT DEFAULT NULL,
  p_idempotency_key TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_retailer public.retailers%ROWTYPE;
  v_existing_order public.orders%ROWTYPE;
  v_clean_idem_key TEXT := NULLIF(pg_catalog.btrim(COALESCE(p_idempotency_key, '')), '');
  v_address public.retailer_addresses%ROWTYPE;
  v_settings public.business_settings%ROWTYPE;
  v_gate JSONB;
  v_pending_order_code TEXT;
  v_item JSONB;
  v_product public.products%ROWTYPE;
  v_cat_visible BOOLEAN;
  v_qty INTEGER;
  v_crates INTEGER;
  v_line_total NUMERIC(10,2);
  v_subtotal NUMERIC(10,2) := 0.00;
  v_delivery_charge NUMERIC(10,2) := 0.00;
  v_total_payable NUMERIC(10,2) := 0.00;
  v_order_id UUID;
  v_order_code TEXT;
  v_delivery_code TEXT;
  v_invoice_number TEXT;
  v_payment_code TEXT;
  v_invoice_id UUID;
  v_addr_text TEXT;
  v_addr_snapshot JSONB;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  -- Lock retailer row to prevent race-condition double orders (Rule 4.4)
  SELECT * INTO v_retailer FROM public.retailers WHERE user_id = auth.uid() FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Retailer profile not found.';
  END IF;

  IF v_retailer.approval_status <> 'APPROVED'::public.retailer_status THEN
    RAISE EXCEPTION 'Retailer account is not approved for ordering (status: %).', v_retailer.approval_status;
  END IF;

  -- Idempotency replay check before pending-payment / duplicate creation checks
  IF v_clean_idem_key IS NOT NULL THEN
    SELECT * INTO v_existing_order
    FROM public.orders
    WHERE retailer_id = v_retailer.id
      AND idempotency_key = v_clean_idem_key
    LIMIT 1;

    IF FOUND THEN
      RETURN pg_catalog.jsonb_build_object(
        'order_id', v_existing_order.id,
        'order_code', v_existing_order.order_code,
        'subtotal', v_existing_order.subtotal,
        'delivery_charge', v_existing_order.delivery_charge,
        'total_payable', v_existing_order.total_payable,
        'idempotent_replay', TRUE
      );
    END IF;
  END IF;

  -- Rule 4.1: Schedule Gate
  v_gate := public.is_ordering_window_open(pg_catalog.now());
  IF NOT COALESCE((v_gate->>'is_open')::BOOLEAN, FALSE) THEN
    RAISE EXCEPTION 'ORDERING_WINDOW_CLOSED: %', COALESCE(v_gate->>'reason', 'The ordering window is closed.');
  END IF;

  -- Rule 4.4: Pending OR Partially Paid Ordering Restriction
  SELECT order_code INTO v_pending_order_code
  FROM public.orders
  WHERE retailer_id = v_retailer.id
    AND payment_status IN ('PENDING'::public.payment_status, 'PARTIALLY_PAID'::public.payment_status)
    AND order_status <> 'CANCELLED'::public.order_status
  LIMIT 1;

  IF FOUND THEN
    RAISE EXCEPTION 'PENDING_PAYMENT_BLOCK: Unpaid order % must be settled before placing a new order.', v_pending_order_code;
  END IF;

  IF p_items IS NULL OR pg_catalog.jsonb_typeof(p_items) <> 'array' OR pg_catalog.jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'Order must contain at least one item.';
  END IF;

  SELECT * INTO v_settings FROM public.business_settings WHERE id = 1;

  IF p_address_id IS NOT NULL THEN
    SELECT * INTO v_address FROM public.retailer_addresses WHERE id = p_address_id AND retailer_id = v_retailer.id;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Selected delivery address does not belong to retailer.';
    END IF;
    v_addr_text := v_address.street || ', ' || v_address.area || ', ' || v_address.city || ' ' || v_address.pincode;
    v_addr_snapshot := pg_catalog.to_jsonb(v_address);
  ELSE
    v_addr_text := v_retailer.delivery_address;
    v_addr_snapshot := pg_catalog.jsonb_build_object(
      'business_name', v_retailer.business_name,
      'owner_name', v_retailer.owner_name,
      'phone', v_retailer.phone,
      'address', v_retailer.delivery_address,
      'area', v_retailer.area,
      'city', v_retailer.city,
      'pincode', v_retailer.pincode
    );
  END IF;

  -- Validate every line item & calculate subtotal from authoritative DB prices
  FOR v_item IN SELECT * FROM pg_catalog.jsonb_array_elements(p_items)
  LOOP
    v_qty := (v_item->>'quantity')::INTEGER;
    IF v_qty IS NULL OR v_qty <= 0 THEN
      RAISE EXCEPTION 'Invalid item quantity.';
    END IF;

    SELECT * INTO v_product FROM public.products WHERE id = (v_item->>'product_id')::UUID;
    IF NOT FOUND OR NOT v_product.is_active OR NOT v_product.is_available THEN
      RAISE EXCEPTION 'Product % is unavailable.', COALESCE(v_item->>'product_id', 'unknown');
    END IF;

    SELECT is_visible INTO v_cat_visible FROM public.categories WHERE id = v_product.category_id;
    IF NOT COALESCE(v_cat_visible, FALSE) THEN
      RAISE EXCEPTION 'Product % belongs to an inactive category.', v_product.name_en;
    END IF;

    IF v_qty < v_product.minimum_quantity THEN
      RAISE EXCEPTION 'Quantity for % must be at least %.', v_product.name_en, v_product.minimum_quantity;
    END IF;

    IF ((v_qty - v_product.minimum_quantity) % v_product.quantity_increment) <> 0 THEN
      RAISE EXCEPTION 'Quantity for % must follow increment of % (min %).', v_product.name_en, v_product.quantity_increment, v_product.minimum_quantity;
    END IF;

    v_line_total := pg_catalog.round(v_qty * v_product.wholesale_price, 2);
    v_subtotal := v_subtotal + v_line_total;
  END LOOP;

  IF v_subtotal >= COALESCE(v_settings.free_delivery_threshold, 3000.00) THEN
    v_delivery_charge := 0.00;
  ELSE
    v_delivery_charge := COALESCE(v_settings.delivery_fee, 50.00);
  END IF;

  v_total_payable := v_subtotal + v_delivery_charge;

  IF p_payment_method = 'COD'::public.payment_method AND v_settings.cod_max_order_amount IS NOT NULL AND v_total_payable > v_settings.cod_max_order_amount THEN
    RAISE EXCEPTION 'COD_LIMIT_EXCEEDED: COD orders cannot exceed ₹%.', v_settings.cod_max_order_amount;
  END IF;

  v_order_code := public.generate_code('YM', 'public.seq_order_code', 6);
  v_delivery_code := public.generate_code('YMD', 'public.seq_delivery_code', 6);
  v_invoice_number := public.generate_code('INV', 'public.seq_invoice_number', 5);
  v_payment_code := public.generate_code('PAY', 'public.seq_payment_code', 6);

  INSERT INTO public.orders (
    order_code, retailer_id, order_status, payment_status, delivery_status, payment_method,
    subtotal, delivery_charge, total_payable, amount_paid, delivery_address, delivery_address_snapshot,
    scheduled_slot, special_instructions, idempotency_key
  ) VALUES (
    v_order_code, v_retailer.id, 'PLACED', 'PENDING', 'NOT_ASSIGNED', p_payment_method,
    v_subtotal, v_delivery_charge, v_total_payable, 0.00, v_addr_text, v_addr_snapshot,
    v_retailer.delivery_slot, p_special_instructions, v_clean_idem_key
  ) RETURNING id INTO v_order_id;

  INSERT INTO public.invoices (
    invoice_number, order_id, retailer_id, invoice_date, supplier_snapshot, retailer_snapshot,
    subtotal, delivery_fee, total_payable, amount_received, status, is_gst_exempt
  ) VALUES (
    v_invoice_number, v_order_id, v_retailer.id, (pg_catalog.now() AT TIME ZONE 'Asia/Kolkata')::DATE,
    pg_catalog.jsonb_build_object(
      'firm_name', v_settings.firm_name,
      'legal_entity_name', v_settings.legal_entity_name,
      'fssai', v_settings.fssai_license_number,
      'address', v_settings.central_hub_address,
      'phone', v_settings.operational_phone,
      'email', v_settings.escalation_email
    ),
    v_addr_snapshot,
    v_subtotal, v_delivery_charge, v_total_payable, 0.00, 'ISSUED', TRUE
  ) RETURNING id INTO v_invoice_id;

  FOR v_item IN SELECT * FROM pg_catalog.jsonb_array_elements(p_items)
  LOOP
    v_qty := (v_item->>'quantity')::INTEGER;
    SELECT * INTO v_product FROM public.products WHERE id = (v_item->>'product_id')::UUID;
    v_crates := GREATEST(pg_catalog.ceil(v_qty::NUMERIC / v_product.units_per_crate)::INTEGER, 1);
    v_line_total := pg_catalog.round(v_qty * v_product.wholesale_price, 2);

    INSERT INTO public.order_items (
      order_id, product_id, product_name_snapshot, pack_size_snapshot,
      quantity, crate_count, unit_price_snapshot, line_total,
      fat_percentage_snapshot, snf_percentage_snapshot
    ) VALUES (
      v_order_id, v_product.id, v_product.name_en, v_product.pack_size,
      v_qty, v_crates, v_product.wholesale_price, v_line_total,
      v_product.fat_percentage, v_product.snf_percentage
    );

    INSERT INTO public.invoice_items (
      invoice_id, product_id, product_name, pack_size,
      quantity, crate_count, unit_price, line_total
    ) VALUES (
      v_invoice_id, v_product.id, v_product.name_en, v_product.pack_size,
      v_qty, v_crates, v_product.wholesale_price, v_line_total
    );
  END LOOP;

  INSERT INTO public.deliveries (
    delivery_code, order_id, retailer_id, delivery_status, scheduled_slot
  ) VALUES (
    v_delivery_code, v_order_id, v_retailer.id, 'NOT_ASSIGNED', v_retailer.delivery_slot
  );

  INSERT INTO public.payments (
    payment_code, order_id, retailer_id, amount, amount_received, payment_method, payment_status
  ) VALUES (
    v_payment_code, v_order_id, v_retailer.id, v_total_payable, 0.00, p_payment_method, 'PENDING'
  );

  INSERT INTO public.order_status_history (
    order_id, status_type, from_status, to_status, title, description, actor_id, actor_name
  ) VALUES (
    v_order_id, 'ORDER', NULL, 'PLACED', 'Order Placed',
    'Order ' || v_order_code || ' placed via ' || p_payment_method::TEXT || '.',
    auth.uid(), v_retailer.owner_name
  );

  INSERT INTO public.notifications (
    recipient_user_id, recipient_role, category, priority, event_type,
    title_en, body_en, reference_id, action_route
  ) VALUES
  (
    auth.uid(), 'RETAILER', 'ORDERS', 'NORMAL', 'ORDER_PLACED',
    'Order Placed: ' || v_order_code,
    'Your order for ₹' || v_total_payable::TEXT || ' has been received.',
    v_order_id::TEXT, '/orders/' || v_order_id::TEXT
  ),
  (
    NULL, 'ADMIN', 'ORDERS', 'HIGH', 'ORDER_NEW',
    'New Order: ' || v_order_code,
    v_retailer.business_name || ' placed an order for ₹' || v_total_payable::TEXT || '.',
    v_order_id::TEXT, '/orders'
  );

  RETURN pg_catalog.jsonb_build_object(
    'order_id', v_order_id,
    'order_code', v_order_code,
    'delivery_code', v_delivery_code,
    'invoice_number', v_invoice_number,
    'payment_code', v_payment_code,
    'subtotal', v_subtotal,
    'delivery_charge', v_delivery_charge,
    'total_payable', v_total_payable,
    'idempotent_replay', FALSE
  );
END;
$$;

REVOKE ALL ON FUNCTION public.place_retailer_order(JSONB, public.payment_method, UUID, TEXT, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.place_retailer_order(JSONB, public.payment_method, UUID, TEXT, TEXT) TO authenticated;
