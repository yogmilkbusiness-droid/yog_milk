-- ============================================================================
-- YOG MILK — Phase 6 Admin RBAC Alignment (Corrective Migration)
-- Migration: 20261201001400_phase_6_admin_rbac_alignment.sql
--
-- Purpose:
--   Align PostgreSQL RLS policies, Storage policies, and SECURITY DEFINER RPC
--   role checks with the approved Admin RBAC Permission Matrix:
--     1. SUPER_ADMIN: Full administrative & system access.
--     2. ACCOUNTS_EXECUTIVE: Retailer approval, document verification,
--        payments, refunds, and billing/invoices.
--     3. DISPATCH_COORDINATOR: Order preparation/dispatch, delivery assignment,
--        delivery tracking, and ordering schedule management.
--     4. WAREHOUSE_SUPERVISOR: Product/category management, warehouse order
--        preparation, and delivery warehouse handover (ASSIGNED -> PICKED_UP).
--        Explicitly BLOCKED from assign_delivery_driver().
--
-- NOTE: Does NOT weaken any existing RLS, financial, or SECURITY DEFINER rule.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Catalog & Ordering Schedule RLS Alignment
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "categories_manage_admin" ON public.categories;
CREATE POLICY "categories_manage_admin"
  ON public.categories FOR ALL
  TO authenticated
  USING (public.has_admin_role(ARRAY['SUPER_ADMIN', 'WAREHOUSE_SUPERVISOR']::public.admin_role[]))
  WITH CHECK (public.has_admin_role(ARRAY['SUPER_ADMIN', 'WAREHOUSE_SUPERVISOR']::public.admin_role[]));

DROP POLICY IF EXISTS "products_manage_admin" ON public.products;
CREATE POLICY "products_manage_admin"
  ON public.products FOR ALL
  TO authenticated
  USING (public.has_admin_role(ARRAY['SUPER_ADMIN', 'WAREHOUSE_SUPERVISOR']::public.admin_role[]))
  WITH CHECK (public.has_admin_role(ARRAY['SUPER_ADMIN', 'WAREHOUSE_SUPERVISOR']::public.admin_role[]));

DROP POLICY IF EXISTS "ordering_schedules_manage_admin" ON public.ordering_schedules;
CREATE POLICY "ordering_schedules_manage_admin"
  ON public.ordering_schedules FOR ALL
  TO authenticated
  USING (public.has_admin_role(ARRAY['SUPER_ADMIN', 'DISPATCH_COORDINATOR']::public.admin_role[]))
  WITH CHECK (public.has_admin_role(ARRAY['SUPER_ADMIN', 'DISPATCH_COORDINATOR']::public.admin_role[]));

DROP POLICY IF EXISTS "ordering_schedule_exceptions_manage_admin" ON public.ordering_schedule_exceptions;
CREATE POLICY "ordering_schedule_exceptions_manage_admin"
  ON public.ordering_schedule_exceptions FOR ALL
  TO authenticated
  USING (public.has_admin_role(ARRAY['SUPER_ADMIN', 'DISPATCH_COORDINATOR']::public.admin_role[]))
  WITH CHECK (public.has_admin_role(ARRAY['SUPER_ADMIN', 'DISPATCH_COORDINATOR']::public.admin_role[]));

-- ----------------------------------------------------------------------------
-- 2. Storage Bucket RLS Alignment (product-images & retailer-documents)
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "product_images_admin_write" ON storage.objects;
CREATE POLICY "product_images_admin_write"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'product-images'
    AND name !~ '\.\.'
    AND public.has_admin_role(ARRAY['SUPER_ADMIN', 'WAREHOUSE_SUPERVISOR']::public.admin_role[])
  );

DROP POLICY IF EXISTS "product_images_admin_update" ON storage.objects;
CREATE POLICY "product_images_admin_update"
  ON storage.objects FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'product-images'
    AND public.has_admin_role(ARRAY['SUPER_ADMIN', 'WAREHOUSE_SUPERVISOR']::public.admin_role[])
  )
  WITH CHECK (
    bucket_id = 'product-images'
    AND name !~ '\.\.'
    AND public.has_admin_role(ARRAY['SUPER_ADMIN', 'WAREHOUSE_SUPERVISOR']::public.admin_role[])
  );

DROP POLICY IF EXISTS "product_images_admin_delete" ON storage.objects;
CREATE POLICY "product_images_admin_delete"
  ON storage.objects FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'product-images'
    AND public.has_admin_role(ARRAY['SUPER_ADMIN', 'WAREHOUSE_SUPERVISOR']::public.admin_role[])
  );

DROP POLICY IF EXISTS "retailer_docs_read_own_or_admin" ON storage.objects;
CREATE POLICY "retailer_docs_read_own_or_admin"
  ON storage.objects FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'retailer-documents'
    AND (
      (storage.foldername(name))[1] = public.current_retailer_id()::TEXT
      OR public.has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE']::public.admin_role[])
    )
  );

DROP POLICY IF EXISTS "retailer_docs_upload_own_or_admin" ON storage.objects;
CREATE POLICY "retailer_docs_upload_own_or_admin"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'retailer-documents'
    AND name !~ '\.\.'
    AND (
      (storage.foldername(name))[1] = public.current_retailer_id()::TEXT
      OR public.has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE']::public.admin_role[])
    )
  );

-- ----------------------------------------------------------------------------
-- 2b. Payment Webhook Events RLS Alignment (SUPER_ADMIN only for raw payloads)
--     Service-role webhook ingestion (process_razorpay_payment_event) bypasses RLS.
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "payment_webhook_events_admin_only" ON public.payment_webhook_events;
CREATE POLICY "payment_webhook_events_admin_only"
  ON public.payment_webhook_events FOR SELECT
  TO authenticated
  USING (public.has_admin_role(ARRAY['SUPER_ADMIN']::public.admin_role[]));

-- ----------------------------------------------------------------------------
-- 3. RPC Alignment: admin_advance_order_status
--    Per-transition role enforcement:
--      PLACED -> CONFIRMED:           SUPER_ADMIN, DISPATCH_COORDINATOR
--      CONFIRMED -> PROCESSING:       SUPER_ADMIN, WAREHOUSE_SUPERVISOR
--      PROCESSING -> READY_FOR_DELIVERY: SUPER_ADMIN, WAREHOUSE_SUPERVISOR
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
  IF auth.uid() IS NULL OR NOT public.has_admin_role(ARRAY['SUPER_ADMIN', 'DISPATCH_COORDINATOR', 'WAREHOUSE_SUPERVISOR']::public.admin_role[]) THEN
    RAISE EXCEPTION 'Unauthorized: Insufficient permissions to advance order preparation status.';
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

  -- Preparation stages only; OUT_FOR_DELIVERY / DELIVERED / DELIVERY_FAILED
  -- are driven exclusively by update_delivery_status() to prevent triad drift.
  v_valid := CASE v_order.order_status
    WHEN 'PLACED'::public.order_status THEN p_new_status = 'CONFIRMED'::public.order_status
    WHEN 'CONFIRMED'::public.order_status THEN p_new_status = 'PROCESSING'::public.order_status
    WHEN 'PROCESSING'::public.order_status THEN p_new_status = 'READY_FOR_DELIVERY'::public.order_status
    ELSE FALSE
  END;

  IF NOT v_valid THEN
    RAISE EXCEPTION 'Invalid order preparation transition from % to %. Dispatch/delivery milestones must use update_delivery_status().', v_order.order_status, p_new_status;
  END IF;

  -- Per-transition RBAC enforcement (no arbitrary transitions via general role check)
  IF v_order.order_status = 'PLACED'::public.order_status AND p_new_status = 'CONFIRMED'::public.order_status THEN
    IF NOT public.has_admin_role(ARRAY['SUPER_ADMIN', 'DISPATCH_COORDINATOR']::public.admin_role[]) THEN
      RAISE EXCEPTION 'Unauthorized: Only SUPER_ADMIN or DISPATCH_COORDINATOR may confirm PLACED orders.';
    END IF;
  ELSIF v_order.order_status IN ('CONFIRMED'::public.order_status, 'PROCESSING'::public.order_status) THEN
    IF NOT public.has_admin_role(ARRAY['SUPER_ADMIN', 'WAREHOUSE_SUPERVISOR']::public.admin_role[]) THEN
      RAISE EXCEPTION 'Unauthorized: Only SUPER_ADMIN or WAREHOUSE_SUPERVISOR may advance % to %.', v_order.order_status, p_new_status;
    END IF;
  END IF;

  UPDATE public.orders
  SET order_status = p_new_status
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

-- ----------------------------------------------------------------------------
-- 4. RPC Alignment: assign_delivery_driver (Remove WAREHOUSE_SUPERVISOR)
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
  IF auth.uid() IS NULL OR NOT public.has_admin_role(ARRAY['SUPER_ADMIN', 'DISPATCH_COORDINATOR']::public.admin_role[]) THEN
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

-- ----------------------------------------------------------------------------
-- 5. RPC Alignment: update_delivery_status
--    WAREHOUSE_SUPERVISOR permitted ONLY for warehouse handover (ASSIGNED -> PICKED_UP).
--    All other delivery tracking transitions require SUPER_ADMIN or DISPATCH_COORDINATOR.
-- ----------------------------------------------------------------------------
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
  v_is_dispatch_or_super BOOLEAN := FALSE;
  v_is_warehouse_supervisor BOOLEAN := FALSE;
BEGIN
  IF auth.uid() IS NULL OR NOT public.has_admin_role(ARRAY['SUPER_ADMIN', 'DISPATCH_COORDINATOR', 'WAREHOUSE_SUPERVISOR']::public.admin_role[]) THEN
    RAISE EXCEPTION 'Unauthorized: Insufficient permissions to update delivery status.';
  END IF;

  v_is_dispatch_or_super := public.has_admin_role(ARRAY['SUPER_ADMIN', 'DISPATCH_COORDINATOR']::public.admin_role[]);
  v_is_warehouse_supervisor := public.has_admin_role(ARRAY['WAREHOUSE_SUPERVISOR']::public.admin_role[]);

  IF NOT v_is_dispatch_or_super AND v_is_warehouse_supervisor AND p_new_status <> 'PICKED_UP'::public.delivery_status THEN
    RAISE EXCEPTION 'Unauthorized: WAREHOUSE_SUPERVISOR can only record warehouse handover (PICKED_UP).';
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
-- 6. Explicitly Re-Affirm Least-Privilege RPC Execution Grants
-- ----------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.admin_advance_order_status(UUID, public.order_status, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_advance_order_status(UUID, public.order_status, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.assign_delivery_driver(UUID, TEXT, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.assign_delivery_driver(UUID, TEXT, TEXT, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.update_delivery_status(UUID, public.delivery_status, TEXT, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_delivery_status(UUID, public.delivery_status, TEXT, TEXT, TEXT) TO authenticated;
