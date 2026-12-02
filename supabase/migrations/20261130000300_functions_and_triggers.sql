-- ============================================================================
-- YOG MILK — Migration 03: Hardened Functions, Triggers & Transactional RPCs
-- ============================================================================
-- Security Standards (Decision 3):
--   - SET search_path = '' on ALL functions (fully qualified public.* / pg_catalog.*).
--   - Explicit REVOKE ALL FROM PUBLIC, anon, authenticated on every function.
--   - Minimal GRANT EXECUTE TO authenticated only for user-callable RPCs.
--   - Internal helpers (write_audit_log, triggers) are NEVER directly callable.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Generic Utility Functions & Triggers
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  NEW.updated_at := pg_catalog.now();
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.prevent_append_only_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  RAISE EXCEPTION 'Table % is append-only; % operations are strictly prohibited.', TG_TABLE_NAME, TG_OP;
END;
$$;

CREATE OR REPLACE FUNCTION public.generate_code(p_prefix TEXT, p_seq_name TEXT, p_pad INTEGER DEFAULT 6)
RETURNS TEXT
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
  v_seq BIGINT;
  v_year TEXT := pg_catalog.to_char(pg_catalog.now() AT TIME ZONE 'Asia/Kolkata', 'YYYY');
BEGIN
  EXECUTE pg_catalog.format('SELECT pg_catalog.nextval(%L)', p_seq_name) INTO v_seq;
  RETURN p_prefix || '-' || v_year || '-' || pg_catalog.lpad(v_seq::TEXT, p_pad, '0');
END;
$$;

CREATE OR REPLACE FUNCTION public.generate_retailer_account_code()
RETURNS TEXT
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
  v_seq BIGINT;
BEGIN
  SELECT pg_catalog.nextval('public.seq_retailer_code') INTO v_seq;
  RETURN 'YM-ACC-' || pg_catalog.lpad(v_seq::TEXT, 4, '0');
END;
$$;

CREATE OR REPLACE FUNCTION public.assign_retailer_account_code_on_insert()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  -- Always generate concurrency-safe code for non-service-role inserts;
  -- service_role/seed may supply explicit canonical codes if non-empty.
  IF pg_catalog.current_setting('role', true) = 'service_role'
     AND NEW.account_code IS NOT NULL
     AND pg_catalog.btrim(NEW.account_code) <> '' THEN
    RETURN NEW;
  END IF;

  NEW.account_code := public.generate_retailer_account_code();
  RETURN NEW;
END;
$$;

-- Apply updated_at triggers
CREATE TRIGGER trg_profiles_updated_at BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_user_roles_updated_at BEFORE UPDATE ON public.user_roles FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_retailers_updated_at BEFORE UPDATE ON public.retailers FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_retailer_addresses_updated_at BEFORE UPDATE ON public.retailer_addresses FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_categories_updated_at BEFORE UPDATE ON public.categories FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_products_updated_at BEFORE UPDATE ON public.products FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_ordering_schedules_updated_at BEFORE UPDATE ON public.ordering_schedules FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_orders_updated_at BEFORE UPDATE ON public.orders FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_payments_updated_at BEFORE UPDATE ON public.payments FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_deliveries_updated_at BEFORE UPDATE ON public.deliveries FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_invoices_updated_at BEFORE UPDATE ON public.invoices FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_business_settings_updated_at BEFORE UPDATE ON public.business_settings FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- Retailer account code auto-generation trigger (Task E)
CREATE TRIGGER trg_retailers_assign_account_code
  BEFORE INSERT ON public.retailers
  FOR EACH ROW
  EXECUTE FUNCTION public.assign_retailer_account_code_on_insert();

-- Append-only immutability triggers
CREATE TRIGGER trg_audit_logs_immutable BEFORE UPDATE OR DELETE ON public.audit_logs FOR EACH ROW EXECUTE FUNCTION public.prevent_append_only_mutation();
CREATE TRIGGER trg_order_history_immutable BEFORE UPDATE OR DELETE ON public.order_status_history FOR EACH ROW EXECUTE FUNCTION public.prevent_append_only_mutation();
CREATE TRIGGER trg_delivery_history_immutable BEFORE UPDATE OR DELETE ON public.delivery_status_history FOR EACH ROW EXECUTE FUNCTION public.prevent_append_only_mutation();
CREATE TRIGGER trg_retailer_timeline_immutable BEFORE UPDATE OR DELETE ON public.retailer_timeline_events FOR EACH ROW EXECUTE FUNCTION public.prevent_append_only_mutation();
CREATE TRIGGER trg_payment_tx_immutable BEFORE UPDATE OR DELETE ON public.payment_transactions FOR EACH ROW EXECUTE FUNCTION public.prevent_append_only_mutation();

-- ----------------------------------------------------------------------------
-- 2. Security Helper Functions (Used by RLS & RPCs)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.is_admin_staff()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE user_id = auth.uid() AND is_active = TRUE
  );
$$;

CREATE OR REPLACE FUNCTION public.has_admin_role(p_roles public.admin_role[])
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE user_id = auth.uid() AND is_active = TRUE AND role = ANY(p_roles)
  );
$$;

CREATE OR REPLACE FUNCTION public.current_retailer_id()
RETURNS UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT id FROM public.retailers WHERE user_id = auth.uid() LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.is_approved_retailer()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.retailers
    WHERE user_id = auth.uid() AND approval_status = 'APPROVED'::public.retailer_status
  );
$$;

-- Protect privileged retailer columns from non-admin updates
CREATE OR REPLACE FUNCTION public.protect_retailer_privileged_columns()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF pg_catalog.current_setting('role', true) = 'service_role' OR public.is_admin_staff() THEN
    RETURN NEW;
  END IF;

  IF NEW.approval_status IS DISTINCT FROM OLD.approval_status
     OR NEW.has_pending_payment_block IS DISTINCT FROM OLD.has_pending_payment_block
     OR NEW.account_code IS DISTINCT FROM OLD.account_code
     OR NEW.hold_reason IS DISTINCT FROM OLD.hold_reason
     OR NEW.verified_at IS DISTINCT FROM OLD.verified_at
     OR NEW.verified_by IS DISTINCT FROM OLD.verified_by THEN
    RAISE EXCEPTION 'Unauthorized modification of privileged retailer fields.';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_protect_retailer_cols
  BEFORE UPDATE ON public.retailers
  FOR EACH ROW
  EXECUTE FUNCTION public.protect_retailer_privileged_columns();

-- Sync Rule 4.4 has_pending_payment_block (PENDING or PARTIALLY_PAID on non-cancelled orders)
CREATE OR REPLACE FUNCTION public.sync_retailer_pending_payment_block()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_retailer_id UUID;
  v_has_pending BOOLEAN;
BEGIN
  v_retailer_id := COALESCE(NEW.retailer_id, OLD.retailer_id);

  SELECT EXISTS (
    SELECT 1 FROM public.orders
    WHERE retailer_id = v_retailer_id
      AND payment_status IN ('PENDING'::public.payment_status, 'PARTIALLY_PAID'::public.payment_status)
      AND order_status <> 'CANCELLED'::public.order_status
  ) INTO v_has_pending;

  UPDATE public.retailers
  SET has_pending_payment_block = v_has_pending
  WHERE id = v_retailer_id;

  RETURN COALESCE(NEW, OLD);
END;
$$;

CREATE TRIGGER trg_sync_retailer_pending_block
  AFTER INSERT OR UPDATE OF payment_status, order_status OR DELETE ON public.orders
  FOR EACH ROW
  EXECUTE FUNCTION public.sync_retailer_pending_payment_block();

-- ----------------------------------------------------------------------------
-- 3. Automated Ordering Schedule Evaluator (Rule 4.1)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.is_ordering_window_open(p_check_at TIMESTAMPTZ DEFAULT pg_catalog.now())
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_schedule public.ordering_schedules%ROWTYPE;
  v_ist_ts TIMESTAMP;
  v_ist_date DATE;
  v_ist_time TIME;
  v_iso_dow INTEGER;
  v_exc public.ordering_schedule_exceptions%ROWTYPE;
BEGIN
  SELECT * INTO v_schedule FROM public.ordering_schedules LIMIT 1;

  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object('is_open', FALSE, 'reason', 'Ordering schedule not configured.', 'is_exception', FALSE);
  END IF;

  v_ist_ts := p_check_at AT TIME ZONE v_schedule.timezone;
  v_ist_date := v_ist_ts::DATE;
  v_ist_time := v_ist_ts::TIME;
  v_iso_dow := EXTRACT(ISODOW FROM v_ist_ts)::INTEGER;

  SELECT * INTO v_exc FROM public.ordering_schedule_exceptions WHERE exception_date = v_ist_date LIMIT 1;
  IF FOUND THEN
    RETURN pg_catalog.jsonb_build_object(
      'is_open', FALSE,
      'reason', v_exc.reason,
      'is_exception', TRUE,
      'exception_name', v_exc.name
    );
  END IF;

  IF NOT (v_iso_dow = ANY(v_schedule.operating_days)) THEN
    RETURN pg_catalog.jsonb_build_object(
      'is_open', FALSE,
      'reason', 'The ordering window is closed today. We''ll notify you when ordering opens again.',
      'is_exception', FALSE
    );
  END IF;

  IF v_ist_time < v_schedule.open_time OR v_ist_time >= v_schedule.close_time THEN
    RETURN pg_catalog.jsonb_build_object(
      'is_open', FALSE,
      'reason', 'The ordering window is closed. We''ll notify you when ordering opens again.',
      'is_exception', FALSE,
      'opens_at', v_schedule.open_time::TEXT,
      'closes_at', v_schedule.close_time::TEXT
    );
  END IF;

  RETURN pg_catalog.jsonb_build_object(
    'is_open', TRUE,
    'reason', NULL,
    'is_exception', FALSE,
    'opens_at', v_schedule.open_time::TEXT,
    'closes_at', v_schedule.close_time::TEXT
  );
END;
$$;

-- ----------------------------------------------------------------------------
-- 4. Internal Helper: Hash-Chained Audit Log Writer (NEVER callable directly)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.write_audit_log(
  p_actor_id UUID,
  p_actor_name TEXT,
  p_actor_role TEXT,
  p_action_type TEXT,
  p_action_label TEXT,
  p_target_type TEXT,
  p_target_id TEXT,
  p_before JSONB,
  p_after JSONB,
  p_reason TEXT DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_prev_hash TEXT;
  v_hash TEXT;
BEGIN
  -- Serialize audit chain appends
  PERFORM pg_catalog.pg_advisory_xact_lock(90421001);

  SELECT tamper_seal_hash INTO v_prev_hash
  FROM public.audit_logs
  ORDER BY seq_num DESC
  LIMIT 1;

  v_prev_hash := COALESCE(v_prev_hash, 'GENESIS');

  v_hash := pg_catalog.encode(public.digest(
    v_prev_hash || '|' || COALESCE(p_actor_id::TEXT, 'system') || '|' || p_action_type || '|' || p_target_id || '|' || pg_catalog.now()::TEXT,
    'sha256'
  ), 'hex');

  INSERT INTO public.audit_logs (
    actor_user_id, actor_name, actor_role, action_type, action_label,
    target_entity_type, target_entity_id, before_state, after_state, reason,
    previous_hash, tamper_seal_hash
  ) VALUES (
    p_actor_id, p_actor_name, p_actor_role, p_action_type, p_action_label,
    p_target_type, p_target_id, p_before, p_after, p_reason,
    v_prev_hash, v_hash
  );
END;
$$;

-- ----------------------------------------------------------------------------
-- 5. Transactional RPC: Place Retailer Order (Server-Side Authoritative)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.place_retailer_order(
  p_items JSONB,
  p_payment_method public.payment_method,
  p_address_id UUID DEFAULT NULL,
  p_special_instructions TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_retailer public.retailers%ROWTYPE;
  v_address public.retailer_addresses%ROWTYPE;
  v_settings public.business_settings%ROWTYPE;
  v_gate JSONB;
  v_pending_order_code TEXT;
  v_item JSONB;
  v_product public.products%ROWTYPE;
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
  -- Note: stock_in_crates is advisory-only for this release (Decision 2).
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
    scheduled_slot, special_instructions
  ) VALUES (
    v_order_code, v_retailer.id, 'PLACED', 'PENDING', 'NOT_ASSIGNED', p_payment_method,
    v_subtotal, v_delivery_charge, v_total_payable, 0.00, v_addr_text, v_addr_snapshot,
    v_retailer.delivery_slot, p_special_instructions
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
    'total_payable', v_total_payable
  );
END;
$$;

-- ----------------------------------------------------------------------------
-- 6. Transactional RPC: Cumulative Payment Recording & Refunds (Task C)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.recompute_order_payment_totals(p_order_id UUID)
RETURNS public.payment_status
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_paid NUMERIC(10,2);
  v_refunded NUMERIC(10,2);
  v_net NUMERIC(10,2);
  v_new_status public.payment_status;
BEGIN
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;

  SELECT
    COALESCE(SUM(amount) FILTER (WHERE tx_type = 'PAYMENT'::public.payment_tx_type AND tx_status = 'PAID'::public.payment_status), 0.00),
    COALESCE(SUM(amount) FILTER (WHERE tx_type = 'REFUND'::public.payment_tx_type AND tx_status = 'REFUNDED'::public.payment_status), 0.00)
  INTO v_paid, v_refunded
  FROM public.payment_transactions
  WHERE order_id = p_order_id;

  v_net := GREATEST(v_paid - v_refunded, 0.00);

  IF v_order.order_status = 'CANCELLED'::public.order_status AND v_net = 0.00 THEN
    v_new_status := 'VOIDED'::public.payment_status;
  ELSIF v_refunded > 0.00 AND v_net = 0.00 THEN
    v_new_status := 'REFUNDED'::public.payment_status;
  ELSIF v_net >= v_order.total_payable THEN
    v_new_status := 'PAID'::public.payment_status;
  ELSIF v_net > 0.00 THEN
    v_new_status := 'PARTIALLY_PAID'::public.payment_status;
  ELSE
    v_new_status := 'PENDING'::public.payment_status;
  END IF;

  UPDATE public.payments
  SET amount_received = v_net,
      payment_status = v_new_status,
      verified_at = CASE WHEN v_new_status = 'PAID'::public.payment_status THEN COALESCE(verified_at, pg_catalog.now()) ELSE verified_at END
  WHERE order_id = p_order_id;

  UPDATE public.orders
  SET amount_paid = v_net,
      payment_status = v_new_status
  WHERE id = p_order_id;

  UPDATE public.invoices
  SET amount_received = v_net,
      status = CASE
        WHEN v_order.order_status = 'CANCELLED'::public.order_status AND v_net = 0.00 THEN 'VOIDED'::public.invoice_status
        WHEN v_new_status = 'PAID'::public.payment_status THEN 'PAID'::public.invoice_status
        ELSE 'ISSUED'::public.invoice_status
      END
  WHERE order_id = p_order_id;

  RETURN v_new_status;
END;
$$;

CREATE OR REPLACE FUNCTION public.record_manual_payment(
  p_order_id UUID,
  p_amount NUMERIC,
  p_payment_method public.payment_method,
  p_receipt_number TEXT,
  p_notes TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_admin_name TEXT;
  v_order public.orders%ROWTYPE;
  v_payment public.payments%ROWTYPE;
  v_retailer_user_id UUID;
  v_remaining NUMERIC(10,2);
  v_new_status public.payment_status;
BEGIN
  IF auth.uid() IS NULL OR NOT public.has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE']::public.admin_role[]) THEN
    RAISE EXCEPTION 'Unauthorized: Only Super Admin or Accounts Executive can record payments.';
  END IF;

  IF p_receipt_number IS NULL OR pg_catalog.btrim(p_receipt_number) = '' THEN
    RAISE EXCEPTION 'Receipt / voucher number is mandatory (OD-006).';
  END IF;

  SELECT full_name INTO v_admin_name FROM public.profiles WHERE id = auth.uid();
  v_admin_name := COALESCE(v_admin_name, 'Admin Staff');

  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found.';
  END IF;

  IF v_order.order_status = 'CANCELLED'::public.order_status THEN
    RAISE EXCEPTION 'Cannot record payment for a cancelled order.';
  END IF;

  IF v_order.payment_status = 'PAID'::public.payment_status THEN
    RAISE EXCEPTION 'Order % is already fully paid.', v_order.order_code;
  END IF;

  v_remaining := v_order.total_payable - v_order.amount_paid;
  IF p_amount IS NULL OR p_amount <= 0 OR p_amount > v_remaining THEN
    RAISE EXCEPTION 'Invalid payment amount %. Remaining payable balance is %.', p_amount, v_remaining;
  END IF;

  SELECT * INTO v_payment FROM public.payments WHERE order_id = p_order_id FOR UPDATE;

  -- Insert immutable transaction (uq_payment_tx_receipt_number prevents duplicate receipt)
  INSERT INTO public.payment_transactions (
    payment_id, order_id, retailer_id, tx_type, amount, payment_method, tx_status,
    receipt_number, recorded_by_admin_id, recorded_by_admin_name, notes
  ) VALUES (
    v_payment.id, p_order_id, v_order.retailer_id, 'PAYMENT', p_amount, p_payment_method, 'PAID',
    pg_catalog.btrim(p_receipt_number), auth.uid(), v_admin_name, p_notes
  );

  UPDATE public.payments
  SET payment_method = p_payment_method,
      receipt_number = pg_catalog.btrim(p_receipt_number),
      recorded_by_admin_id = auth.uid(),
      recorded_by_admin_name = v_admin_name,
      notes = p_notes
  WHERE id = v_payment.id;

  v_new_status := public.recompute_order_payment_totals(p_order_id);

  INSERT INTO public.order_status_history (
    order_id, status_type, from_status, to_status, title, description, notes, actor_id, actor_name
  ) VALUES (
    p_order_id, 'PAYMENT', v_order.payment_status::TEXT, v_new_status::TEXT,
    'Payment Recorded',
    'Manual payment of ₹' || p_amount::TEXT || ' recorded (Receipt: ' || pg_catalog.btrim(p_receipt_number) || ').',
    p_notes, auth.uid(), v_admin_name
  );

  SELECT user_id INTO v_retailer_user_id FROM public.retailers WHERE id = v_order.retailer_id;
  IF v_retailer_user_id IS NOT NULL THEN
    INSERT INTO public.notifications (
      recipient_user_id, recipient_role, category, priority, event_type,
      title_en, body_en, reference_id, action_route
    ) VALUES (
      v_retailer_user_id, 'RETAILER', 'PAYMENTS', 'NORMAL', 'PAYMENT_RECEIVED',
      'Payment Received: ' || v_order.order_code,
      '₹' || p_amount::TEXT || ' recorded against order ' || v_order.order_code || ' (Status: ' || v_new_status::TEXT || ').',
      p_order_id::TEXT, '/payments'
    );
  END IF;

  PERFORM public.write_audit_log(
    auth.uid(), v_admin_name, 'ADMIN', 'PAYMENT_RECORDED', 'Manual Payment Recorded',
    'PAYMENT', v_payment.payment_code,
    pg_catalog.jsonb_build_object('payment_status', v_order.payment_status, 'amount_paid', v_order.amount_paid),
    pg_catalog.jsonb_build_object('payment_status', v_new_status, 'tx_amount', p_amount, 'receipt', pg_catalog.btrim(p_receipt_number)),
    p_notes
  );

  RETURN pg_catalog.jsonb_build_object(
    'success', TRUE,
    'order_code', v_order.order_code,
    'payment_code', v_payment.payment_code,
    'payment_status', v_new_status,
    'amount_paid', v_order.amount_paid + p_amount
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.record_payment_refund(
  p_order_id UUID,
  p_refund_amount NUMERIC,
  p_reason TEXT,
  p_reference TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_admin_name TEXT;
  v_order public.orders%ROWTYPE;
  v_payment public.payments%ROWTYPE;
  v_new_status public.payment_status;
BEGIN
  IF auth.uid() IS NULL OR NOT public.has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE']::public.admin_role[]) THEN
    RAISE EXCEPTION 'Unauthorized: Only Super Admin or Accounts Executive can record refunds.';
  END IF;

  IF p_reason IS NULL OR pg_catalog.btrim(p_reason) = '' THEN
    RAISE EXCEPTION 'Refund reason is mandatory.';
  END IF;

  SELECT full_name INTO v_admin_name FROM public.profiles WHERE id = auth.uid();
  v_admin_name := COALESCE(v_admin_name, 'Admin Staff');

  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found.';
  END IF;

  IF p_refund_amount IS NULL OR p_refund_amount <= 0 OR p_refund_amount > v_order.amount_paid THEN
    RAISE EXCEPTION 'Invalid refund amount %. Net paid amount is %.', p_refund_amount, v_order.amount_paid;
  END IF;

  SELECT * INTO v_payment FROM public.payments WHERE order_id = p_order_id FOR UPDATE;

  INSERT INTO public.payment_transactions (
    payment_id, order_id, retailer_id, tx_type, amount, payment_method, tx_status,
    receipt_number, recorded_by_admin_id, recorded_by_admin_name, notes
  ) VALUES (
    v_payment.id, p_order_id, v_order.retailer_id, 'REFUND', p_refund_amount, v_payment.payment_method, 'REFUNDED',
    p_reference, auth.uid(), v_admin_name, p_reason
  );

  v_new_status := public.recompute_order_payment_totals(p_order_id);

  INSERT INTO public.order_status_history (
    order_id, status_type, from_status, to_status, title, description, notes, actor_id, actor_name
  ) VALUES (
    p_order_id, 'PAYMENT', v_order.payment_status::TEXT, v_new_status::TEXT,
    'Refund Recorded',
    'Refund of ₹' || p_refund_amount::TEXT || ' recorded.',
    p_reason, auth.uid(), v_admin_name
  );

  PERFORM public.write_audit_log(
    auth.uid(), v_admin_name, 'ADMIN', 'PAYMENT_RECORDED', 'Payment Refund Recorded',
    'PAYMENT', v_payment.payment_code,
    pg_catalog.jsonb_build_object('amount_paid', v_order.amount_paid),
    pg_catalog.jsonb_build_object('refund_amount', p_refund_amount, 'payment_status', v_new_status),
    p_reason
  );

  RETURN pg_catalog.jsonb_build_object('success', TRUE, 'order_code', v_order.order_code, 'payment_status', v_new_status);
END;
$$;

-- ----------------------------------------------------------------------------
-- 7. Transactional RPCs: Simplified Delivery Workflow (Task B & ADR-013)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.assign_delivery_driver(
  p_order_id UUID,
  p_driver_name TEXT,
  p_driver_phone TEXT,
  p_common_van_info TEXT DEFAULT 'Yog Milk Delivery Van'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_admin_name TEXT;
  v_delivery public.deliveries%ROWTYPE;
  v_order public.orders%ROWTYPE;
  v_retailer_user_id UUID;
BEGIN
  IF auth.uid() IS NULL OR NOT public.has_admin_role(ARRAY['SUPER_ADMIN', 'DISPATCH_COORDINATOR', 'WAREHOUSE_SUPERVISOR']::public.admin_role[]) THEN
    RAISE EXCEPTION 'Unauthorized: Insufficient permissions to assign driver.';
  END IF;

  IF pg_catalog.btrim(COALESCE(p_driver_name, '')) = '' OR pg_catalog.btrim(COALESCE(p_driver_phone, '')) = '' THEN
    RAISE EXCEPTION 'Driver name and driver phone are required.';
  END IF;

  SELECT full_name INTO v_admin_name FROM public.profiles WHERE id = auth.uid();
  v_admin_name := COALESCE(v_admin_name, 'Dispatch Admin');

  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.order_status = 'CANCELLED'::public.order_status THEN
    RAISE EXCEPTION 'Cannot assign driver to missing or cancelled order.';
  END IF;

  SELECT * INTO v_delivery FROM public.deliveries WHERE order_id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Delivery record not found for order.';
  END IF;

  IF v_delivery.delivery_status IN ('DELIVERED'::public.delivery_status, 'RETURNED'::public.delivery_status) THEN
    RAISE EXCEPTION 'Cannot reassign driver for completed delivery (%).', v_delivery.delivery_status;
  END IF;

  UPDATE public.deliveries
  SET driver_name = pg_catalog.btrim(p_driver_name),
      driver_phone = pg_catalog.btrim(p_driver_phone),
      common_van_info = COALESCE(NULLIF(pg_catalog.btrim(p_common_van_info), ''), 'Yog Milk Delivery Van'),
      delivery_status = 'ASSIGNED'
  WHERE id = v_delivery.id;

  UPDATE public.orders SET delivery_status = 'ASSIGNED' WHERE id = p_order_id;

  INSERT INTO public.delivery_status_history (
    delivery_id, from_status, to_status, title, description, note, actor_id, actor_name
  ) VALUES (
    v_delivery.id, v_delivery.delivery_status, 'ASSIGNED', 'Assigned',
    'Delivery driver assigned.',
    'Driver: ' || pg_catalog.btrim(p_driver_name) || ' • ' || pg_catalog.btrim(p_driver_phone),
    auth.uid(), v_admin_name
  );

  SELECT user_id INTO v_retailer_user_id FROM public.retailers WHERE id = v_order.retailer_id;
  IF v_retailer_user_id IS NOT NULL THEN
    INSERT INTO public.notifications (
      recipient_user_id, recipient_role, category, priority, event_type,
      title_en, body_en, reference_id, action_route
    ) VALUES (
      v_retailer_user_id, 'RETAILER', 'DELIVERIES', 'NORMAL', 'DELIVERY_ASSIGNED',
      'Driver Assigned: ' || v_order.order_code,
      'Driver ' || pg_catalog.btrim(p_driver_name) || ' (' || pg_catalog.btrim(p_driver_phone) || ') assigned.',
      p_order_id::TEXT, '/orders/' || p_order_id::TEXT || '/tracking'
    );
  END IF;

  PERFORM public.write_audit_log(
    auth.uid(), v_admin_name, 'ADMIN', 'DELIVERY_ASSIGNED', 'Delivery Driver Assigned',
    'DELIVERY', v_delivery.delivery_code,
    pg_catalog.jsonb_build_object('driver_name', v_delivery.driver_name, 'delivery_status', v_delivery.delivery_status),
    pg_catalog.jsonb_build_object('driver_name', pg_catalog.btrim(p_driver_name), 'driver_phone', pg_catalog.btrim(p_driver_phone), 'delivery_status', 'ASSIGNED')
  );

  RETURN pg_catalog.jsonb_build_object('success', TRUE, 'delivery_code', v_delivery.delivery_code);
END;
$$;

CREATE OR REPLACE FUNCTION public.update_delivery_status(
  p_delivery_id UUID,
  p_new_status public.delivery_status,
  p_failure_reason TEXT DEFAULT NULL,
  p_follow_up_action TEXT DEFAULT NULL,
  p_notes TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_admin_name TEXT;
  v_delivery public.deliveries%ROWTYPE;
  v_order public.orders%ROWTYPE;
  v_retailer_user_id UUID;
  v_valid BOOLEAN := FALSE;
BEGIN
  IF auth.uid() IS NULL OR NOT public.has_admin_role(ARRAY['SUPER_ADMIN', 'DISPATCH_COORDINATOR', 'WAREHOUSE_SUPERVISOR']::public.admin_role[]) THEN
    RAISE EXCEPTION 'Unauthorized: Insufficient permissions to update delivery status.';
  END IF;

  SELECT full_name INTO v_admin_name FROM public.profiles WHERE id = auth.uid();
  v_admin_name := COALESCE(v_admin_name, 'Dispatch Admin');

  SELECT * INTO v_delivery FROM public.deliveries WHERE id = p_delivery_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Delivery record not found.';
  END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = v_delivery.order_id FOR UPDATE;
  IF v_order.order_status = 'CANCELLED'::public.order_status AND p_new_status <> 'RETURNED'::public.delivery_status THEN
    RAISE EXCEPTION 'Cannot update delivery for a cancelled order.';
  END IF;

  IF v_delivery.delivery_status = p_new_status THEN
    RAISE EXCEPTION 'Delivery % is already in status %.', v_delivery.delivery_code, p_new_status;
  END IF;

  -- Strict transition validation
  v_valid := CASE v_delivery.delivery_status
    WHEN 'NOT_ASSIGNED'::public.delivery_status THEN p_new_status = 'ASSIGNED'::public.delivery_status
    WHEN 'ASSIGNED'::public.delivery_status THEN p_new_status IN ('PICKED_UP'::public.delivery_status, 'DELIVERY_FAILED'::public.delivery_status)
    WHEN 'PICKED_UP'::public.delivery_status THEN p_new_status IN ('OUT_FOR_DELIVERY'::public.delivery_status, 'DELIVERY_FAILED'::public.delivery_status)
    WHEN 'OUT_FOR_DELIVERY'::public.delivery_status THEN p_new_status IN ('DELIVERED'::public.delivery_status, 'DELIVERY_FAILED'::public.delivery_status)
    WHEN 'DELIVERY_FAILED'::public.delivery_status THEN p_new_status IN ('ASSIGNED'::public.delivery_status, 'RETURNED'::public.delivery_status)
    ELSE FALSE
  END;

  IF NOT v_valid THEN
    RAISE EXCEPTION 'Invalid delivery transition from % to %.', v_delivery.delivery_status, p_new_status;
  END IF;

  IF p_new_status = 'ASSIGNED'::public.delivery_status AND (v_delivery.driver_name IS NULL OR v_delivery.driver_phone IS NULL) THEN
    RAISE EXCEPTION 'Driver name and phone must be assigned before marking ASSIGNED.';
  END IF;

  IF p_new_status = 'DELIVERY_FAILED'::public.delivery_status AND pg_catalog.btrim(COALESCE(p_failure_reason, '')) = '' THEN
    RAISE EXCEPTION 'Failure reason is required when marking delivery failed.';
  END IF;

  UPDATE public.deliveries
  SET delivery_status = p_new_status,
      dispatched_at = CASE WHEN p_new_status = 'OUT_FOR_DELIVERY'::public.delivery_status THEN COALESCE(dispatched_at, pg_catalog.now()) ELSE dispatched_at END,
      delivered_at = CASE WHEN p_new_status = 'DELIVERED'::public.delivery_status THEN pg_catalog.now() ELSE delivered_at END,
      failure_reason = COALESCE(p_failure_reason, failure_reason),
      follow_up_action = COALESCE(p_follow_up_action, follow_up_action),
      dispatch_notes = COALESCE(p_notes, dispatch_notes)
  WHERE id = p_delivery_id;

  -- Synchronize order delivery_status (and order_status for dispatch/delivery milestones)
  UPDATE public.orders
  SET delivery_status = p_new_status,
      order_status = CASE
        WHEN p_new_status = 'OUT_FOR_DELIVERY'::public.delivery_status AND order_status IN ('READY_FOR_DELIVERY'::public.order_status, 'PROCESSING'::public.order_status) THEN 'OUT_FOR_DELIVERY'::public.order_status
        WHEN p_new_status = 'DELIVERED'::public.delivery_status AND order_status <> 'CANCELLED'::public.order_status THEN 'DELIVERED'::public.order_status
        WHEN p_new_status = 'DELIVERY_FAILED'::public.delivery_status AND order_status <> 'CANCELLED'::public.order_status THEN 'DELIVERY_FAILED'::public.order_status
        ELSE order_status
      END,
      delivered_at = CASE WHEN p_new_status = 'DELIVERED'::public.delivery_status THEN pg_catalog.now() ELSE delivered_at END
  WHERE id = v_order.id;

  INSERT INTO public.delivery_status_history (
    delivery_id, from_status, to_status, title, description, note, actor_id, actor_name
  ) VALUES (
    p_delivery_id, v_delivery.delivery_status, p_new_status,
    'Delivery ' || p_new_status::TEXT,
    'Delivery moved from ' || v_delivery.delivery_status::TEXT || ' to ' || p_new_status::TEXT || '.',
    COALESCE(p_failure_reason, p_notes), auth.uid(), v_admin_name
  );

  INSERT INTO public.order_status_history (
    order_id, status_type, from_status, to_status, title, description, notes, actor_id, actor_name
  ) VALUES (
    v_order.id, 'DELIVERY', v_delivery.delivery_status::TEXT, p_new_status::TEXT,
    'Delivery ' || p_new_status::TEXT,
    'Delivery status updated to ' || p_new_status::TEXT || '.',
    COALESCE(p_failure_reason, p_notes), auth.uid(), v_admin_name
  );

  SELECT user_id INTO v_retailer_user_id FROM public.retailers WHERE id = v_order.retailer_id;
  IF v_retailer_user_id IS NOT NULL THEN
    INSERT INTO public.notifications (
      recipient_user_id, recipient_role, category, priority, event_type,
      title_en, body_en, reference_id, action_route
    ) VALUES (
      v_retailer_user_id, 'RETAILER', 'DELIVERIES',
      CASE WHEN p_new_status = 'DELIVERY_FAILED'::public.delivery_status THEN 'HIGH'::public.notification_priority ELSE 'NORMAL'::public.notification_priority END,
      'DELIVERY_UPDATE',
      'Delivery Update: ' || v_order.order_code,
      'Your order delivery is now ' || p_new_status::TEXT || '.',
      v_order.id::TEXT, '/orders/' || v_order.id::TEXT || '/tracking'
    );
  END IF;

  PERFORM public.write_audit_log(
    auth.uid(), v_admin_name, 'ADMIN', 'DELIVERY_STATUS_CHANGED', 'Delivery Status Updated',
    'DELIVERY', v_delivery.delivery_code,
    pg_catalog.jsonb_build_object('delivery_status', v_delivery.delivery_status),
    pg_catalog.jsonb_build_object('delivery_status', p_new_status),
    COALESCE(p_failure_reason, p_notes)
  );

  RETURN pg_catalog.jsonb_build_object('success', TRUE, 'delivery_code', v_delivery.delivery_code, 'delivery_status', p_new_status);
END;
$$;

-- ----------------------------------------------------------------------------
-- 8. Transactional RPCs: Strict Order Lifecycle, Cancel & Retailer Approval
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_advance_order_status(
  p_order_id UUID,
  p_new_status public.order_status,
  p_notes TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_admin_name TEXT;
  v_order public.orders%ROWTYPE;
  v_retailer_user_id UUID;
  v_valid BOOLEAN := FALSE;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_admin_staff() THEN
    RAISE EXCEPTION 'Unauthorized: Admin access required.';
  END IF;

  SELECT full_name INTO v_admin_name FROM public.profiles WHERE id = auth.uid();
  v_admin_name := COALESCE(v_admin_name, 'Admin Staff');

  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found.';
  END IF;

  IF v_order.order_status = p_new_status THEN
    RAISE EXCEPTION 'Order % is already in status %.', v_order.order_code, p_new_status;
  END IF;

  -- Strict sequential order progression (Task D)
  v_valid := CASE v_order.order_status
    WHEN 'PLACED'::public.order_status THEN p_new_status = 'CONFIRMED'::public.order_status
    WHEN 'CONFIRMED'::public.order_status THEN p_new_status = 'PROCESSING'::public.order_status
    WHEN 'PROCESSING'::public.order_status THEN p_new_status = 'READY_FOR_DELIVERY'::public.order_status
    WHEN 'READY_FOR_DELIVERY'::public.order_status THEN p_new_status = 'OUT_FOR_DELIVERY'::public.order_status
    WHEN 'OUT_FOR_DELIVERY'::public.order_status THEN p_new_status IN ('DELIVERED'::public.order_status, 'DELIVERY_FAILED'::public.order_status)
    WHEN 'DELIVERY_FAILED'::public.order_status THEN p_new_status = 'OUT_FOR_DELIVERY'::public.order_status
    ELSE FALSE
  END;

  IF NOT v_valid THEN
    RAISE EXCEPTION 'Invalid order transition from % to %.', v_order.order_status, p_new_status;
  END IF;

  IF p_new_status IN ('OUT_FOR_DELIVERY'::public.order_status, 'DELIVERED'::public.order_status)
     AND v_order.delivery_status = 'NOT_ASSIGNED'::public.delivery_status THEN
    RAISE EXCEPTION 'Cannot move order to % before assigning a delivery driver.', p_new_status;
  END IF;

  UPDATE public.orders
  SET order_status = p_new_status,
      delivered_at = CASE WHEN p_new_status = 'DELIVERED'::public.order_status THEN pg_catalog.now() ELSE delivered_at END
  WHERE id = p_order_id;

  INSERT INTO public.order_status_history (
    order_id, status_type, from_status, to_status, title, description, notes, actor_id, actor_name
  ) VALUES (
    p_order_id, 'ORDER', v_order.order_status::TEXT, p_new_status::TEXT,
    'Order ' || p_new_status::TEXT,
    'Order status updated from ' || v_order.order_status::TEXT || ' to ' || p_new_status::TEXT || '.',
    p_notes, auth.uid(), v_admin_name
  );

  SELECT user_id INTO v_retailer_user_id FROM public.retailers WHERE id = v_order.retailer_id;
  IF v_retailer_user_id IS NOT NULL THEN
    INSERT INTO public.notifications (
      recipient_user_id, recipient_role, category, priority, event_type,
      title_en, body_en, reference_id, action_route
    ) VALUES (
      v_retailer_user_id, 'RETAILER', 'ORDERS', 'NORMAL', 'ORDER_STATUS_CHANGED',
      'Order Update: ' || v_order.order_code,
      'Your order status is now ' || p_new_status::TEXT || '.',
      p_order_id::TEXT, '/orders/' || p_order_id::TEXT
    );
  END IF;

  PERFORM public.write_audit_log(
    auth.uid(), v_admin_name, 'ADMIN', 'ORDER_CONFIRMED', 'Order Status Updated',
    'ORDER', v_order.order_code,
    pg_catalog.jsonb_build_object('order_status', v_order.order_status),
    pg_catalog.jsonb_build_object('order_status', p_new_status),
    p_notes
  );

  RETURN pg_catalog.jsonb_build_object('success', TRUE, 'order_code', v_order.order_code, 'order_status', p_new_status);
END;
$$;

CREATE OR REPLACE FUNCTION public.cancel_order_atomic(
  p_order_id UUID,
  p_reason TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_is_admin BOOLEAN := public.is_admin_staff();
  v_retailer_id UUID := public.current_retailer_id();
  v_actor_name TEXT;
  v_order public.orders%ROWTYPE;
  v_retailer_user_id UUID;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF pg_catalog.btrim(COALESCE(p_reason, '')) = '' THEN
    RAISE EXCEPTION 'Cancellation reason is mandatory.';
  END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found.';
  END IF;

  IF NOT v_is_admin THEN
    IF v_order.retailer_id IS DISTINCT FROM v_retailer_id THEN
      RAISE EXCEPTION 'Unauthorized: Order belongs to another retailer.';
    END IF;
    IF v_order.order_status NOT IN ('PLACED'::public.order_status, 'CONFIRMED'::public.order_status)
       OR v_order.delivery_status <> 'NOT_ASSIGNED'::public.delivery_status THEN
      RAISE EXCEPTION 'Order cannot be self-cancelled once processing or dispatch has started.';
    END IF;
  END IF;

  IF v_order.order_status IN ('DELIVERED'::public.order_status, 'CANCELLED'::public.order_status) THEN
    RAISE EXCEPTION 'Order is already in terminal state %.', v_order.order_status;
  END IF;

  IF v_order.delivery_status IN ('OUT_FOR_DELIVERY'::public.delivery_status, 'DELIVERED'::public.delivery_status) THEN
    RAISE EXCEPTION 'Cannot cancel order while delivery is %.', v_order.delivery_status;
  END IF;

  SELECT full_name INTO v_actor_name FROM public.profiles WHERE id = auth.uid();
  v_actor_name := COALESCE(v_actor_name, 'System');

  UPDATE public.orders
  SET order_status = 'CANCELLED',
      delivery_status = CASE WHEN delivery_status <> 'NOT_ASSIGNED'::public.delivery_status THEN 'RETURNED'::public.delivery_status ELSE delivery_status END,
      cancellation_reason = pg_catalog.btrim(p_reason)
  WHERE id = p_order_id;

  UPDATE public.deliveries
  SET delivery_status = CASE WHEN delivery_status <> 'NOT_ASSIGNED'::public.delivery_status THEN 'RETURNED'::public.delivery_status ELSE delivery_status END,
      dispatch_notes = COALESCE(dispatch_notes || ' | ', '') || 'Order cancelled: ' || pg_catalog.btrim(p_reason)
  WHERE order_id = p_order_id;

  PERFORM public.recompute_order_payment_totals(p_order_id);

  INSERT INTO public.order_status_history (
    order_id, status_type, from_status, to_status, title, description, notes, actor_id, actor_name
  ) VALUES (
    p_order_id, 'ORDER', v_order.order_status::TEXT, 'CANCELLED',
    'Order Cancelled', 'Order cancelled. Pending payment voided if applicable.',
    p_reason, auth.uid(), v_actor_name
  );

  SELECT user_id INTO v_retailer_user_id FROM public.retailers WHERE id = v_order.retailer_id;
  IF v_retailer_user_id IS NOT NULL THEN
    INSERT INTO public.notifications (
      recipient_user_id, recipient_role, category, priority, event_type,
      title_en, body_en, reference_id, action_route
    ) VALUES (
      v_retailer_user_id, 'RETAILER', 'ORDERS', 'HIGH', 'ORDER_CANCELLED',
      'Order Cancelled: ' || v_order.order_code,
      'Order ' || v_order.order_code || ' was cancelled. Reason: ' || pg_catalog.btrim(p_reason),
      p_order_id::TEXT, '/orders/' || p_order_id::TEXT
    );
  END IF;

  PERFORM public.write_audit_log(
    auth.uid(), v_actor_name, CASE WHEN v_is_admin THEN 'ADMIN' ELSE 'RETAILER' END,
    'ORDER_CANCELLED', 'Order Cancelled', 'ORDER', v_order.order_code,
    pg_catalog.jsonb_build_object('order_status', v_order.order_status),
    pg_catalog.jsonb_build_object('order_status', 'CANCELLED'),
    p_reason
  );

  RETURN pg_catalog.jsonb_build_object('success', TRUE, 'order_code', v_order.order_code);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_update_retailer_status(
  p_retailer_id UUID,
  p_status public.retailer_status,
  p_reason TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_admin_name TEXT;
  v_retailer public.retailers%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL OR NOT public.has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE']::public.admin_role[]) THEN
    RAISE EXCEPTION 'Unauthorized: Insufficient permissions to update retailer status.';
  END IF;

  SELECT full_name INTO v_admin_name FROM public.profiles WHERE id = auth.uid();
  v_admin_name := COALESCE(v_admin_name, 'Admin Staff');

  SELECT * INTO v_retailer FROM public.retailers WHERE id = p_retailer_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Retailer not found.';
  END IF;

  IF p_status IN ('SUSPENDED'::public.retailer_status, 'BLOCKED'::public.retailer_status, 'REJECTED'::public.retailer_status, 'DEACTIVATED'::public.retailer_status)
     AND pg_catalog.btrim(COALESCE(p_reason, '')) = '' THEN
    RAISE EXCEPTION 'Reason is required when setting retailer status to %.', p_status;
  END IF;

  UPDATE public.retailers
  SET approval_status = p_status,
      hold_reason = CASE WHEN p_status = 'APPROVED'::public.retailer_status THEN NULL ELSE p_reason END,
      verified_at = CASE WHEN p_status = 'APPROVED'::public.retailer_status THEN COALESCE(verified_at, pg_catalog.now()) ELSE verified_at END,
      verified_by = CASE WHEN p_status = 'APPROVED'::public.retailer_status THEN COALESCE(verified_by, auth.uid()) ELSE verified_by END
  WHERE id = p_retailer_id;

  INSERT INTO public.retailer_timeline_events (
    retailer_id, title, description, actor_id, actor_name, actor_role, category
  ) VALUES (
    p_retailer_id,
    'Status Changed to ' || p_status::TEXT,
    COALESCE(p_reason, 'Account status updated by ' || v_admin_name || '.'),
    auth.uid(), v_admin_name, 'ADMIN', 'VERIFICATION'
  );

  IF v_retailer.user_id IS NOT NULL THEN
    INSERT INTO public.notifications (
      recipient_user_id, recipient_role, category, priority, event_type,
      title_en, body_en, reference_id, action_route
    ) VALUES (
      v_retailer.user_id, 'RETAILER', 'SYSTEM', 'HIGH', 'RETAILER_APPROVAL',
      'Account Status: ' || p_status::TEXT,
      COALESCE(p_reason, 'Your YOG MILK retailer account status is now ' || p_status::TEXT || '.'),
      p_retailer_id::TEXT, '/home'
    );
  END IF;

  PERFORM public.write_audit_log(
    auth.uid(), v_admin_name, 'ADMIN',
    CASE WHEN p_status = 'APPROVED'::public.retailer_status THEN 'RETAILER_APPROVED' ELSE 'RETAILER_SUSPENDED' END,
    'Retailer Status Updated', 'RETAILER', v_retailer.account_code,
    pg_catalog.jsonb_build_object('approval_status', v_retailer.approval_status),
    pg_catalog.jsonb_build_object('approval_status', p_status),
    p_reason
  );

  RETURN pg_catalog.jsonb_build_object('success', TRUE, 'account_code', v_retailer.account_code, 'approval_status', p_status);
END;
$$;

-- ----------------------------------------------------------------------------
-- 9. Explicit Function Privilege Hardening (Decision 3)
-- ----------------------------------------------------------------------------
-- Revoke default PUBLIC / anon / authenticated access on ALL functions
REVOKE ALL ON FUNCTION public.set_updated_at() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prevent_append_only_mutation() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.generate_code(TEXT, TEXT, INTEGER) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.generate_retailer_account_code() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.assign_retailer_account_code_on_insert() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.protect_retailer_privileged_columns() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.sync_retailer_pending_payment_block() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.write_audit_log(UUID, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, JSONB, JSONB, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.recompute_order_payment_totals(UUID) FROM PUBLIC, anon, authenticated;

-- RLS helpers & schedule evaluator: authenticated only
REVOKE ALL ON FUNCTION public.is_admin_staff() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_admin_staff() TO authenticated;

REVOKE ALL ON FUNCTION public.has_admin_role(public.admin_role[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.has_admin_role(public.admin_role[]) TO authenticated;

REVOKE ALL ON FUNCTION public.current_retailer_id() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.current_retailer_id() TO authenticated;

REVOKE ALL ON FUNCTION public.is_approved_retailer() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_approved_retailer() TO authenticated;

REVOKE ALL ON FUNCTION public.is_ordering_window_open(TIMESTAMPTZ) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_ordering_window_open(TIMESTAMPTZ) TO authenticated;

-- Transactional RPCs: authenticated only (internal role/ownership checks enforced inside)
REVOKE ALL ON FUNCTION public.place_retailer_order(JSONB, public.payment_method, UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.place_retailer_order(JSONB, public.payment_method, UUID, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.record_manual_payment(UUID, NUMERIC, public.payment_method, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_manual_payment(UUID, NUMERIC, public.payment_method, TEXT, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.record_payment_refund(UUID, NUMERIC, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_payment_refund(UUID, NUMERIC, TEXT, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.assign_delivery_driver(UUID, TEXT, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.assign_delivery_driver(UUID, TEXT, TEXT, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.update_delivery_status(UUID, public.delivery_status, TEXT, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_delivery_status(UUID, public.delivery_status, TEXT, TEXT, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.admin_advance_order_status(UUID, public.order_status, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_advance_order_status(UUID, public.order_status, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.cancel_order_atomic(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.cancel_order_atomic(UUID, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.admin_update_retailer_status(UUID, public.retailer_status, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_update_retailer_status(UUID, public.retailer_status, TEXT) TO authenticated;
