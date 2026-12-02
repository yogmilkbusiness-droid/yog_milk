-- ============================================================================
-- YOG MILK — Migration 09: Phase 5.2 Security, Payment & Delivery Hardening
-- ============================================================================
-- Forward-only corrective migration preserving 000100–000800 intact.
-- Addresses Phase 5.2 Fixes:
--   1. Consistent SUPER_ADMIN / ACCOUNTS_EXECUTIVE document verification auth
--   2. Explicit service_role GRANT & reliable auth check for Razorpay RPC
--   3. Comprehensive Razorpay webhook validation & idempotency
--   4. FCM device_tokens cross-user takeover prevention & safe token rotation
--   5. Delivery prerequisite enforcement (READY_FOR_DELIVERY) & lock order
--   6. Admin role-based notification mark_all_notifications_read() support
--   7. Refund reference uniqueness & net refundable calculation on cancel
--   8. pgcrypto extension dependency verification via pg_depend/pg_extension
--   9. Neutralize any remaining unverified business_settings placeholders
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 10. Resolve pgcrypto digest(bytea, text) strictly via pg_extension dependency
-- ----------------------------------------------------------------------------
DO $$
DECLARE
  v_pgcrypto_schema TEXT;
BEGIN
  SELECT n.nspname INTO v_pgcrypto_schema
  FROM pg_proc p
  JOIN pg_namespace n ON n.oid = p.pronamespace
  JOIN pg_depend d ON d.objid = p.oid AND d.deptype = 'e'
  JOIN pg_extension e ON e.oid = d.refobjid AND e.extname = 'pgcrypto'
  WHERE p.proname = 'digest'
    AND pg_catalog.pg_get_function_identity_arguments(p.oid) = 'bytea, text'
  LIMIT 1;

  IF v_pgcrypto_schema IS NULL THEN
    RAISE EXCEPTION 'Trusted pgcrypto extension function digest(bytea, text) not found.';
  END IF;

  EXECUTE pg_catalog.format(
    $fn$
    CREATE OR REPLACE FUNCTION public.sha256_hex(p_input TEXT)
    RETURNS TEXT
    LANGUAGE sql
    IMMUTABLE
    SECURITY DEFINER
    SET search_path = ''
    AS $body$
      SELECT pg_catalog.encode(%I.digest(pg_catalog.convert_to(p_input, 'UTF8'), 'sha256'), 'hex');
    $body$;
    $fn$,
    v_pgcrypto_schema
  );
END;
$$;

REVOKE ALL ON FUNCTION public.sha256_hex(TEXT) FROM PUBLIC, anon, authenticated;

-- ----------------------------------------------------------------------------
-- 1. Critical Fix 1: Consistent Retailer Document Verification Authorization
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.is_service_role_context()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT pg_catalog.current_setting('role', true) = 'service_role'
      OR COALESCE((pg_catalog.current_setting('request.jwt.claims', true)::jsonb ->> 'role'), '') = 'service_role';
$$;

REVOKE ALL ON FUNCTION public.is_service_role_context() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.protect_retailer_document_verification()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_can_verify BOOLEAN := public.is_service_role_context()
    OR public.has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE']::public.admin_role[]);
BEGIN
  IF v_can_verify THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'INSERT' THEN
    IF NEW.status <> 'PENDING_REVIEW'::public.document_status
       OR NEW.verified_at IS NOT NULL
       OR NEW.verified_by IS NOT NULL THEN
      RAISE EXCEPTION 'Unauthorized: Only Super Admin or Accounts Executive can set document verification fields.';
    END IF;
  ELSIF TG_OP = 'UPDATE' THEN
    IF NEW.status IS DISTINCT FROM OLD.status
       OR NEW.verified_at IS DISTINCT FROM OLD.verified_at
       OR NEW.verified_by IS DISTINCT FROM OLD.verified_by THEN
      RAISE EXCEPTION 'Unauthorized: Only Super Admin or Accounts Executive can modify document verification fields.';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.protect_retailer_document_verification() FROM PUBLIC, anon, authenticated;

DROP POLICY IF EXISTS "retailer_documents_update_admin" ON public.retailer_documents;
CREATE POLICY "retailer_documents_update_admin"
  ON public.retailer_documents FOR UPDATE
  TO authenticated
  USING (public.has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE']::public.admin_role[]))
  WITH CHECK (public.has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE']::public.admin_role[]));

-- ----------------------------------------------------------------------------
-- 2 & 3. Critical Fix 2 & 3: Razorpay Order Binding, Validation & Privileges
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.register_razorpay_order(
  p_order_id UUID,
  p_provider_order_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
BEGIN
  IF NOT public.is_service_role_context() THEN
    RAISE EXCEPTION 'Forbidden: Only service_role can bind Razorpay order references.';
  END IF;

  IF pg_catalog.btrim(COALESCE(p_provider_order_id, '')) = '' THEN
    RAISE EXCEPTION 'provider_order_id is required.';
  END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.order_status = 'CANCELLED'::public.order_status THEN
    RAISE EXCEPTION 'Cannot bind Razorpay order to missing or cancelled order.';
  END IF;

  UPDATE public.payments
  SET provider_order_id = pg_catalog.btrim(p_provider_order_id)
  WHERE order_id = p_order_id;

  RETURN pg_catalog.jsonb_build_object('success', TRUE, 'order_id', p_order_id, 'provider_order_id', pg_catalog.btrim(p_provider_order_id));
END;
$$;

REVOKE ALL ON FUNCTION public.register_razorpay_order(UUID, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.register_razorpay_order(UUID, TEXT) TO service_role;

-- Drop 8-arg signature if it exists so we have one unambiguous 9-arg signature with DEFAULT 'INR'
DROP FUNCTION IF EXISTS public.process_razorpay_payment_event(TEXT, TEXT, TEXT, UUID, TEXT, TEXT, NUMERIC, BOOLEAN);

CREATE OR REPLACE FUNCTION public.process_razorpay_payment_event(
  p_event_id TEXT,
  p_event_type TEXT,
  p_payload_hash TEXT,
  p_order_id UUID,
  p_provider_order_id TEXT,
  p_provider_payment_id TEXT,
  p_amount NUMERIC,
  p_success BOOLEAN,
  p_currency TEXT DEFAULT 'INR'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_payment public.payments%ROWTYPE;
  v_remaining NUMERIC(10,2);
  v_new_status public.payment_status;
BEGIN
  IF NOT public.is_service_role_context() THEN
    RAISE EXCEPTION 'Forbidden: Webhook processor may only be invoked by trusted service_role.';
  END IF;

  IF pg_catalog.btrim(COALESCE(p_event_id, '')) = ''
     OR pg_catalog.btrim(COALESCE(p_provider_order_id, '')) = ''
     OR pg_catalog.btrim(COALESCE(p_provider_payment_id, '')) = '' THEN
    RAISE EXCEPTION 'Missing required Razorpay event_id, provider_order_id, or provider_payment_id.';
  END IF;

  IF p_event_type NOT IN ('payment.captured', 'payment.failed', 'order.paid') THEN
    RAISE EXCEPTION 'Unsupported Razorpay event_type: %.', COALESCE(p_event_type, 'NULL');
  END IF;

  IF pg_catalog.upper(COALESCE(p_currency, '')) <> 'INR' THEN
    RAISE EXCEPTION 'Unsupported currency %. Expected INR.', COALESCE(p_currency, 'NULL');
  END IF;

  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Payment amount must be strictly positive.';
  END IF;

  -- Idempotency check 1: event_id
  INSERT INTO public.payment_webhook_events (event_id, event_type, payload_hash, status)
  VALUES (pg_catalog.btrim(p_event_id), p_event_type, COALESCE(p_payload_hash, ''), 'PROCESSED')
  ON CONFLICT (event_id) DO NOTHING;

  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object('success', TRUE, 'idempotent_skip', TRUE, 'reason', 'duplicate_event_id');
  END IF;

  -- Lock order & payment
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found for Razorpay webhook.';
  END IF;

  IF v_order.order_status = 'CANCELLED'::public.order_status THEN
    RAISE EXCEPTION 'Cannot apply payment webhook to a cancelled order.';
  END IF;

  SELECT * INTO v_payment FROM public.payments WHERE order_id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Payment record not found for order %.', v_order.order_code;
  END IF;

  -- Validate provider_order_id binding
  IF v_payment.provider_order_id IS NOT NULL
     AND v_payment.provider_order_id IS DISTINCT FROM pg_catalog.btrim(p_provider_order_id) THEN
    RAISE EXCEPTION 'Razorpay provider_order_id mismatch for order %.', v_order.order_code;
  END IF;

  IF p_success THEN
    -- Idempotency check 2: provider_payment_id already settled
    IF EXISTS (
      SELECT 1 FROM public.payment_transactions
      WHERE provider_payment_id = pg_catalog.btrim(p_provider_payment_id)
        AND tx_status = 'PAID'::public.payment_status
    ) THEN
      RETURN pg_catalog.jsonb_build_object('success', TRUE, 'idempotent_skip', TRUE, 'reason', 'duplicate_provider_payment_id');
    END IF;

    v_remaining := v_order.total_payable - v_order.amount_paid;
    IF p_amount > v_remaining THEN
      RAISE EXCEPTION 'Payment amount % exceeds remaining payable balance %.', p_amount, v_remaining;
    END IF;

    INSERT INTO public.payment_transactions (
      payment_id, order_id, retailer_id, tx_type, amount, payment_method, tx_status,
      provider_payment_id, recorded_by_admin_name, notes
    ) VALUES (
      v_payment.id, p_order_id, v_order.retailer_id, 'PAYMENT', p_amount, 'ONLINE', 'PAID',
      pg_catalog.btrim(p_provider_payment_id), 'Razorpay Webhook', 'Verified gateway payment ' || pg_catalog.btrim(p_provider_payment_id)
    );

    UPDATE public.payments
    SET provider_order_id = COALESCE(provider_order_id, pg_catalog.btrim(p_provider_order_id)),
        provider_payment_id = pg_catalog.btrim(p_provider_payment_id)
    WHERE id = v_payment.id;

    v_new_status := public.recompute_order_payment_totals(p_order_id);

    INSERT INTO public.order_status_history (
      order_id, status_type, from_status, to_status, title, description, actor_name
    ) VALUES (
      p_order_id, 'PAYMENT', v_order.payment_status::TEXT, v_new_status::TEXT,
      'Online Payment Captured',
      'Razorpay payment ₹' || p_amount::TEXT || ' captured (' || pg_catalog.btrim(p_provider_payment_id) || ').',
      'Razorpay Webhook'
    );
  ELSE
    INSERT INTO public.payment_transactions (
      payment_id, order_id, retailer_id, tx_type, amount, payment_method, tx_status,
      provider_payment_id, recorded_by_admin_name, notes
    ) VALUES (
      v_payment.id, p_order_id, v_order.retailer_id, 'PAYMENT', p_amount, 'ONLINE', 'FAILED',
      pg_catalog.btrim(p_provider_payment_id), 'Razorpay Webhook', 'Failed gateway attempt'
    );
    v_new_status := v_order.payment_status;
  END IF;

  RETURN pg_catalog.jsonb_build_object('success', TRUE, 'payment_status', v_new_status);
END;
$$;

REVOKE ALL ON FUNCTION public.process_razorpay_payment_event(TEXT, TEXT, TEXT, UUID, TEXT, TEXT, NUMERIC, BOOLEAN, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.process_razorpay_payment_event(TEXT, TEXT, TEXT, UUID, TEXT, TEXT, NUMERIC, BOOLEAN, TEXT) TO service_role;

-- ----------------------------------------------------------------------------
-- 4. Critical Fix 4: FCM Device Token Ownership Protection & Rotation
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.register_device_token(
  p_fcm_token TEXT,
  p_platform TEXT DEFAULT 'ANDROID'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_token TEXT := pg_catalog.btrim(COALESCE(p_fcm_token, ''));
  v_existing public.device_tokens%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF v_token = '' THEN
    RAISE EXCEPTION 'FCM token is required.';
  END IF;

  SELECT * INTO v_existing FROM public.device_tokens WHERE fcm_token = v_token FOR UPDATE;

  IF FOUND THEN
    IF v_existing.user_id IS DISTINCT FROM auth.uid() THEN
      RAISE EXCEPTION 'Forbidden: Device token belongs to another user and cannot be reassigned.';
    END IF;

    UPDATE public.device_tokens
    SET platform = p_platform,
        is_active = TRUE,
        last_seen_at = pg_catalog.now()
    WHERE id = v_existing.id;
  ELSE
    INSERT INTO public.device_tokens (user_id, fcm_token, platform, is_active, last_seen_at)
    VALUES (auth.uid(), v_token, p_platform, TRUE, pg_catalog.now());
  END IF;

  RETURN pg_catalog.jsonb_build_object('success', TRUE);
END;
$$;

CREATE OR REPLACE FUNCTION public.rotate_device_token(
  p_old_token TEXT,
  p_new_token TEXT,
  p_platform TEXT DEFAULT 'ANDROID'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_old TEXT := pg_catalog.btrim(COALESCE(p_old_token, ''));
  v_new TEXT := pg_catalog.btrim(COALESCE(p_new_token, ''));
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF v_old <> '' THEN
    UPDATE public.device_tokens
    SET is_active = FALSE
    WHERE fcm_token = v_old AND user_id = auth.uid();
  END IF;

  RETURN public.register_device_token(v_new, p_platform);
END;
$$;

REVOKE ALL ON FUNCTION public.register_device_token(TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.register_device_token(TEXT, TEXT) TO authenticated;
REVOKE ALL ON FUNCTION public.rotate_device_token(TEXT, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rotate_device_token(TEXT, TEXT, TEXT) TO authenticated;

-- ----------------------------------------------------------------------------
-- 5. Critical Fix 5: Delivery Prerequisites (READY_FOR_DELIVERY) & Lock Order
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
  v_order public.orders%ROWTYPE;
  v_delivery public.deliveries%ROWTYPE;
  v_retailer_user_id UUID;
  v_target_status public.delivery_status;
BEGIN
  IF auth.uid() IS NULL OR NOT public.has_admin_role(ARRAY['SUPER_ADMIN', 'DISPATCH_COORDINATOR', 'WAREHOUSE_SUPERVISOR']::public.admin_role[]) THEN
    RAISE EXCEPTION 'Unauthorized: Insufficient permissions to assign driver.';
  END IF;

  IF pg_catalog.btrim(COALESCE(p_driver_name, '')) = '' OR pg_catalog.btrim(COALESCE(p_driver_phone, '')) = '' THEN
    RAISE EXCEPTION 'Driver name and driver phone are required.';
  END IF;

  SELECT full_name INTO v_admin_name FROM public.profiles WHERE id = auth.uid();
  v_admin_name := COALESCE(v_admin_name, 'Dispatch Admin');

  -- Lock orders BEFORE deliveries (deadlock-free)
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.order_status = 'CANCELLED'::public.order_status THEN
    RAISE EXCEPTION 'Cannot assign driver to missing or cancelled order.';
  END IF;

  IF v_order.order_status NOT IN ('READY_FOR_DELIVERY'::public.order_status, 'OUT_FOR_DELIVERY'::public.order_status, 'DELIVERY_FAILED'::public.order_status) THEN
    RAISE EXCEPTION 'Order % must reach READY_FOR_DELIVERY before assigning a driver (current: %).', v_order.order_code, v_order.order_status;
  END IF;

  SELECT * INTO v_delivery FROM public.deliveries WHERE order_id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Delivery record not found for order.';
  END IF;

  IF v_delivery.delivery_status IN ('DELIVERED'::public.delivery_status, 'RETURNED'::public.delivery_status) THEN
    RAISE EXCEPTION 'Cannot reassign driver for completed delivery (%).', v_delivery.delivery_status;
  END IF;

  -- Preserve active delivery status (PICKED_UP / OUT_FOR_DELIVERY) on driver reassignment
  v_target_status := CASE
    WHEN v_delivery.delivery_status IN ('NOT_ASSIGNED'::public.delivery_status, 'DELIVERY_FAILED'::public.delivery_status) THEN 'ASSIGNED'::public.delivery_status
    ELSE v_delivery.delivery_status
  END;

  UPDATE public.deliveries
  SET driver_name = pg_catalog.btrim(p_driver_name),
      driver_phone = pg_catalog.btrim(p_driver_phone),
      common_van_info = COALESCE(NULLIF(pg_catalog.btrim(p_common_van_info), ''), 'Yog Milk Delivery Van'),
      delivery_status = v_target_status
  WHERE id = v_delivery.id;

  UPDATE public.orders SET delivery_status = v_target_status WHERE id = p_order_id;

  INSERT INTO public.delivery_status_history (
    delivery_id, from_status, to_status, title, description, note, actor_id, actor_name
  ) VALUES (
    v_delivery.id, v_delivery.delivery_status, v_target_status,
    CASE WHEN v_delivery.delivery_status = v_target_status THEN 'Driver Reassigned' ELSE 'Assigned' END,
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
    pg_catalog.jsonb_build_object('driver_name', pg_catalog.btrim(p_driver_name), 'driver_phone', pg_catalog.btrim(p_driver_phone), 'delivery_status', v_target_status)
  );

  RETURN pg_catalog.jsonb_build_object('success', TRUE, 'delivery_code', v_delivery.delivery_code, 'delivery_status', v_target_status);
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
  v_order_id UUID;
  v_order public.orders%ROWTYPE;
  v_delivery public.deliveries%ROWTYPE;
  v_retailer_user_id UUID;
  v_valid BOOLEAN := FALSE;
BEGIN
  IF auth.uid() IS NULL OR NOT public.has_admin_role(ARRAY['SUPER_ADMIN', 'DISPATCH_COORDINATOR', 'WAREHOUSE_SUPERVISOR']::public.admin_role[]) THEN
    RAISE EXCEPTION 'Unauthorized: Insufficient permissions to update delivery status.';
  END IF;

  SELECT full_name INTO v_admin_name FROM public.profiles WHERE id = auth.uid();
  v_admin_name := COALESCE(v_admin_name, 'Dispatch Admin');

  SELECT order_id INTO v_order_id FROM public.deliveries WHERE id = p_delivery_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Delivery record not found.';
  END IF;

  -- Lock orders BEFORE deliveries
  SELECT * INTO v_order FROM public.orders WHERE id = v_order_id FOR UPDATE;
  SELECT * INTO v_delivery FROM public.deliveries WHERE id = p_delivery_id FOR UPDATE;

  IF v_order.order_status = 'CANCELLED'::public.order_status AND p_new_status <> 'RETURNED'::public.delivery_status THEN
    RAISE EXCEPTION 'Cannot update delivery for a cancelled order.';
  END IF;

  IF p_new_status IN ('ASSIGNED'::public.delivery_status, 'PICKED_UP'::public.delivery_status, 'OUT_FOR_DELIVERY'::public.delivery_status, 'DELIVERED'::public.delivery_status)
     AND v_order.order_status NOT IN ('READY_FOR_DELIVERY'::public.order_status, 'OUT_FOR_DELIVERY'::public.order_status, 'DELIVERY_FAILED'::public.order_status) THEN
    RAISE EXCEPTION 'Order % must be READY_FOR_DELIVERY before delivery progression (current: %).', v_order.order_code, v_order.order_status;
  END IF;

  IF v_delivery.delivery_status = p_new_status THEN
    RAISE EXCEPTION 'Delivery % is already in status %.', v_delivery.delivery_code, p_new_status;
  END IF;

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

  IF p_new_status IN ('ASSIGNED'::public.delivery_status, 'PICKED_UP'::public.delivery_status, 'OUT_FOR_DELIVERY'::public.delivery_status, 'DELIVERED'::public.delivery_status)
     AND (v_delivery.driver_name IS NULL OR v_delivery.driver_phone IS NULL) THEN
    RAISE EXCEPTION 'Driver name and phone must be assigned before %.', p_new_status;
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

  UPDATE public.orders
  SET delivery_status = p_new_status,
      order_status = CASE
        WHEN p_new_status = 'OUT_FOR_DELIVERY'::public.delivery_status AND order_status <> 'CANCELLED'::public.order_status THEN 'OUT_FOR_DELIVERY'::public.order_status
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
-- 8. Notification Permission Review: Support Admin Role Notifications
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.mark_all_notifications_read()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_updated INTEGER;
  v_is_admin BOOLEAN := public.is_admin_staff();
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  UPDATE public.notifications
  SET is_read = TRUE,
      read_at = pg_catalog.now()
  WHERE is_read = FALSE
    AND (
      recipient_user_id = auth.uid()
      OR (v_is_admin AND recipient_role = 'ADMIN' AND recipient_user_id IS NULL)
    );

  GET DIAGNOSTICS v_updated = ROW_COUNT;
  RETURN pg_catalog.jsonb_build_object('success', TRUE, 'updated_count', v_updated);
END;
$$;

-- ----------------------------------------------------------------------------
-- 9. Refund Reference Uniqueness & Explicit Net Refundable Calculation
-- ----------------------------------------------------------------------------
CREATE UNIQUE INDEX IF NOT EXISTS uq_payment_tx_refund_ref
  ON public.payment_transactions(receipt_number)
  WHERE receipt_number IS NOT NULL AND tx_status = 'REFUNDED';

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
  v_delivery public.deliveries%ROWTYPE;
  v_retailer_user_id UUID;
  v_net_paid NUMERIC(10,2);
  v_new_payment_status public.payment_status;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF pg_catalog.btrim(COALESCE(p_reason, '')) = '' THEN
    RAISE EXCEPTION 'Cancellation reason is mandatory.';
  END IF;

  -- Lock orders BEFORE deliveries
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found.';
  END IF;

  SELECT * INTO v_delivery FROM public.deliveries WHERE order_id = p_order_id FOR UPDATE;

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

  -- Compute net settled amount directly from immutable payment_transactions (gross paid - prior refunds)
  SELECT GREATEST(
    COALESCE(SUM(amount) FILTER (WHERE tx_type = 'PAYMENT'::public.payment_tx_type AND tx_status = 'PAID'::public.payment_status), 0.00)
    - COALESCE(SUM(amount) FILTER (WHERE tx_type = 'REFUND'::public.payment_tx_type AND tx_status = 'REFUNDED'::public.payment_status), 0.00),
    0.00
  ) INTO v_net_paid
  FROM public.payment_transactions
  WHERE order_id = p_order_id;

  UPDATE public.orders
  SET order_status = 'CANCELLED',
      delivery_status = CASE WHEN delivery_status <> 'NOT_ASSIGNED'::public.delivery_status THEN 'RETURNED'::public.delivery_status ELSE delivery_status END,
      cancellation_reason = pg_catalog.btrim(p_reason)
  WHERE id = p_order_id;

  IF FOUND AND v_delivery.delivery_status <> 'NOT_ASSIGNED'::public.delivery_status THEN
    UPDATE public.deliveries
    SET delivery_status = 'RETURNED',
        dispatch_notes = COALESCE(dispatch_notes || ' | ', '') || 'Order cancelled: ' || pg_catalog.btrim(p_reason)
    WHERE id = v_delivery.id;

    INSERT INTO public.delivery_status_history (
      delivery_id, from_status, to_status, title, description, note, actor_id, actor_name
    ) VALUES (
      v_delivery.id, v_delivery.delivery_status, 'RETURNED',
      'Delivery Returned (Order Cancelled)',
      'Delivery marked RETURNED following order cancellation.',
      p_reason, auth.uid(), v_actor_name
    );
  END IF;

  v_new_payment_status := public.recompute_order_payment_totals(p_order_id);

  INSERT INTO public.order_status_history (
    order_id, status_type, from_status, to_status, title, description, notes, actor_id, actor_name
  ) VALUES (
    p_order_id, 'ORDER', v_order.order_status::TEXT, 'CANCELLED',
    'Order Cancelled',
    CASE
      WHEN v_net_paid > 0 THEN 'Order cancelled. Net settled amount ₹' || v_net_paid::TEXT || ' retained in ledger for refund settlement.'
      ELSE 'Order cancelled. Pending payment voided.'
    END,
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
    pg_catalog.jsonb_build_object('order_status', v_order.order_status, 'net_paid', v_net_paid),
    pg_catalog.jsonb_build_object('order_status', 'CANCELLED', 'payment_status', v_new_payment_status),
    p_reason
  );

  RETURN pg_catalog.jsonb_build_object(
    'success', TRUE,
    'order_code', v_order.order_code,
    'payment_status', v_new_payment_status,
    'refundable_amount', v_net_paid
  );
END;
$$;

-- ----------------------------------------------------------------------------
-- 11. Business Settings Configuration Verification (Neutralize Sample Values)
-- ----------------------------------------------------------------------------
UPDATE public.business_settings
SET legal_entity_name = CASE WHEN legal_entity_name LIKE '%PVT. LTD.%' THEN 'YOG MILK' ELSE legal_entity_name END,
    fssai_license_number = CASE WHEN fssai_license_number = '11524022000189' THEN 'PENDING_CONFIGURATION' ELSE fssai_license_number END,
    central_hub_address = CASE WHEN central_hub_address LIKE '%Devlali%' THEN 'PENDING_CONFIGURATION' ELSE central_hub_address END,
    operational_phone = CASE WHEN operational_phone = '+91 98201 54321' THEN 'PENDING_CONFIGURATION' ELSE operational_phone END,
    escalation_email = CASE WHEN escalation_email = 'care@yogmilk.in' THEN 'PENDING_CONFIGURATION' ELSE escalation_email END,
    invoice_return_memo = 'Non-GST Commercial Invoice / Delivery Memo.'
WHERE id = 1;
