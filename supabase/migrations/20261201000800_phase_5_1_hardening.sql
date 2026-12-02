-- ============================================================================
-- YOG MILK — Migration 08: Phase 5.1 Security, Financial & Workflow Hardening
-- ============================================================================
-- Forward-only corrective migration addressing Phase 5.1 Findings C1–C9:
--   C1: Prevent retailer document self-verification + admin_verify_retailer_document()
--   C2: Restrict notification updates to is_read/read_at + mark_notification_read() RPCs
--   C3: Single authoritative delivery workflow + standardized lock order (orders -> deliveries)
--   C4: Cancellation delivery_status_history + payment settlement retention
--   C5: Full canonical audit hash-chain + verify_audit_log_chain()
--   C6: Safe pgcrypto schema resolution (public vs extensions)
--   C8: Neutralize unverified legal/business placeholders & non-GST wording
--   C9: FCM device_tokens table + Razorpay webhook settlement RPC
-- ============================================================================

-- ----------------------------------------------------------------------------
-- C6: Safe pgcrypto schema resolution (creates public.sha256_hex wrapper)
-- ----------------------------------------------------------------------------
DO $$
DECLARE
  v_pgcrypto_schema TEXT;
BEGIN
  SELECT n.nspname INTO v_pgcrypto_schema
  FROM pg_proc p
  JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE p.proname = 'digest'
    AND pg_catalog.pg_get_function_identity_arguments(p.oid) = 'bytea, text'
  LIMIT 1;

  IF v_pgcrypto_schema IS NULL THEN
    RAISE EXCEPTION 'pgcrypto digest(bytea, text) not found in any schema. Enable pgcrypto extension first.';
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
-- C1: Prevent Retailer Document Self-Verification
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "retailer_documents_insert_own" ON public.retailer_documents;

CREATE POLICY "retailer_documents_insert_own"
  ON public.retailer_documents FOR INSERT
  TO authenticated
  WITH CHECK (
    (
      retailer_id = public.current_retailer_id()
      AND status = 'PENDING_REVIEW'::public.document_status
      AND verified_at IS NULL
      AND verified_by IS NULL
    )
    OR public.is_admin_staff()
  );

CREATE OR REPLACE FUNCTION public.protect_retailer_document_verification()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF pg_catalog.current_setting('role', true) = 'service_role' OR public.is_admin_staff() THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'INSERT' THEN
    IF NEW.status <> 'PENDING_REVIEW'::public.document_status
       OR NEW.verified_at IS NOT NULL
       OR NEW.verified_by IS NOT NULL THEN
      RAISE EXCEPTION 'Retailers cannot self-verify documents or supply verification metadata.';
    END IF;
  ELSIF TG_OP = 'UPDATE' THEN
    IF NEW.status IS DISTINCT FROM OLD.status
       OR NEW.verified_at IS DISTINCT FROM OLD.verified_at
       OR NEW.verified_by IS DISTINCT FROM OLD.verified_by THEN
      RAISE EXCEPTION 'Unauthorized modification of document verification fields.';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_retailer_document_verification ON public.retailer_documents;
CREATE TRIGGER trg_protect_retailer_document_verification
  BEFORE INSERT OR UPDATE ON public.retailer_documents
  FOR EACH ROW
  EXECUTE FUNCTION public.protect_retailer_document_verification();

REVOKE ALL ON FUNCTION public.protect_retailer_document_verification() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.admin_verify_retailer_document(
  p_document_id UUID,
  p_status public.document_status,
  p_notes TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_admin_name TEXT;
  v_doc public.retailer_documents%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL OR NOT public.has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE']::public.admin_role[]) THEN
    RAISE EXCEPTION 'Unauthorized: Only Super Admin or Accounts Executive can verify documents.';
  END IF;

  IF p_status NOT IN ('VERIFIED'::public.document_status, 'REJECTED'::public.document_status) THEN
    RAISE EXCEPTION 'Document verification status must be VERIFIED or REJECTED.';
  END IF;

  SELECT full_name INTO v_admin_name FROM public.profiles WHERE id = auth.uid();
  v_admin_name := COALESCE(v_admin_name, 'Admin Staff');

  SELECT * INTO v_doc FROM public.retailer_documents WHERE id = p_document_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Retailer document not found.';
  END IF;

  UPDATE public.retailer_documents
  SET status = p_status,
      verified_at = pg_catalog.now(),
      verified_by = auth.uid()
  WHERE id = p_document_id;

  INSERT INTO public.retailer_timeline_events (
    retailer_id, title, description, actor_id, actor_name, actor_role, category
  ) VALUES (
    v_doc.retailer_id,
    'Document ' || p_status::TEXT || ': ' || v_doc.title,
    COALESCE(p_notes, 'Document ' || v_doc.document_type::TEXT || ' marked ' || p_status::TEXT || '.'),
    auth.uid(), v_admin_name, 'ADMIN', 'VERIFICATION'
  );

  PERFORM public.write_audit_log(
    auth.uid(), v_admin_name, 'ADMIN', 'RETAILER_APPROVED', 'Retailer Document Reviewed',
    'RETAILER', v_doc.retailer_id::TEXT,
    pg_catalog.jsonb_build_object('document_id', v_doc.id, 'status', v_doc.status),
    pg_catalog.jsonb_build_object('document_id', v_doc.id, 'status', p_status),
    p_notes
  );

  RETURN pg_catalog.jsonb_build_object('success', TRUE, 'document_id', v_doc.id, 'status', p_status);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_verify_retailer_document(UUID, public.document_status, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_verify_retailer_document(UUID, public.document_status, TEXT) TO authenticated;

-- ----------------------------------------------------------------------------
-- C2: Restrict Notification Updates to Read State Only
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "notifications_update_read_own" ON public.notifications;

CREATE POLICY "notifications_update_read_own"
  ON public.notifications FOR UPDATE
  TO authenticated
  USING (
    recipient_user_id = auth.uid()
    OR (recipient_role = 'ADMIN' AND public.is_admin_staff())
  )
  WITH CHECK (
    recipient_user_id = auth.uid()
    OR (recipient_role = 'ADMIN' AND public.is_admin_staff())
  );

-- Column-level trigger ensures non-admin users can ONLY change is_read and read_at
CREATE OR REPLACE FUNCTION public.protect_notification_immutable_columns()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF pg_catalog.current_setting('role', true) = 'service_role' OR public.is_admin_staff() THEN
    RETURN NEW;
  END IF;

  IF NEW.recipient_user_id IS DISTINCT FROM OLD.recipient_user_id
     OR NEW.recipient_role IS DISTINCT FROM OLD.recipient_role
     OR NEW.category IS DISTINCT FROM OLD.category
     OR NEW.priority IS DISTINCT FROM OLD.priority
     OR NEW.event_type IS DISTINCT FROM OLD.event_type
     OR NEW.title_en IS DISTINCT FROM OLD.title_en
     OR NEW.title_hi IS DISTINCT FROM OLD.title_hi
     OR NEW.title_mr IS DISTINCT FROM OLD.title_mr
     OR NEW.body_en IS DISTINCT FROM OLD.body_en
     OR NEW.body_hi IS DISTINCT FROM OLD.body_hi
     OR NEW.body_mr IS DISTINCT FROM OLD.body_mr
     OR NEW.reference_id IS DISTINCT FROM OLD.reference_id
     OR NEW.action_route IS DISTINCT FROM OLD.action_route
     OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
    RAISE EXCEPTION 'Unauthorized modification of notification content or metadata.';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_notification_columns ON public.notifications;
CREATE TRIGGER trg_protect_notification_columns
  BEFORE UPDATE ON public.notifications
  FOR EACH ROW
  EXECUTE FUNCTION public.protect_notification_immutable_columns();

REVOKE ALL ON FUNCTION public.protect_notification_immutable_columns() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.mark_notification_read(p_notification_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_notif public.notifications%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  SELECT * INTO v_notif FROM public.notifications WHERE id = p_notification_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Notification not found.';
  END IF;

  IF v_notif.recipient_user_id IS DISTINCT FROM auth.uid()
     AND NOT (v_notif.recipient_role = 'ADMIN' AND public.is_admin_staff()) THEN
    RAISE EXCEPTION 'Unauthorized: Notification belongs to another user.';
  END IF;

  IF NOT v_notif.is_read THEN
    UPDATE public.notifications
    SET is_read = TRUE,
        read_at = pg_catalog.now()
    WHERE id = p_notification_id;
  END IF;

  RETURN pg_catalog.jsonb_build_object('success', TRUE, 'id', p_notification_id, 'is_read', TRUE);
END;
$$;

CREATE OR REPLACE FUNCTION public.mark_all_notifications_read()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_updated INTEGER;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  UPDATE public.notifications
  SET is_read = TRUE,
      read_at = pg_catalog.now()
  WHERE recipient_user_id = auth.uid()
    AND is_read = FALSE;

  GET DIAGNOSTICS v_updated = ROW_COUNT;
  RETURN pg_catalog.jsonb_build_object('success', TRUE, 'updated_count', v_updated);
END;
$$;

REVOKE ALL ON FUNCTION public.mark_notification_read(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mark_notification_read(UUID) TO authenticated;
REVOKE ALL ON FUNCTION public.mark_all_notifications_read() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mark_all_notifications_read() TO authenticated;

-- ----------------------------------------------------------------------------
-- C5: Complete Canonical Audit Hash-Chain + Verification Function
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
  v_now TIMESTAMPTZ := pg_catalog.now();
  v_seq BIGINT;
  v_payload TEXT;
  v_hash TEXT;
BEGIN
  -- Serialize audit chain appends so concurrent transactions form a strict linear chain
  PERFORM pg_catalog.pg_advisory_xact_lock(90421001);

  SELECT tamper_seal_hash INTO v_prev_hash
  FROM public.audit_logs
  ORDER BY seq_num DESC
  LIMIT 1;

  v_prev_hash := COALESCE(v_prev_hash, 'GENESIS');
  v_seq := pg_catalog.nextval(pg_catalog.pg_get_serial_sequence('public.audit_logs', 'seq_num'));

  -- Canonical JSON serialization covering every security-relevant field
  v_payload := pg_catalog.jsonb_build_object(
    'seq_num', v_seq,
    'previous_hash', v_prev_hash,
    'actor_user_id', COALESCE(p_actor_id::TEXT, ''),
    'actor_name', COALESCE(p_actor_name, ''),
    'actor_role', COALESCE(p_actor_role, ''),
    'action_type', COALESCE(p_action_type, ''),
    'action_label', COALESCE(p_action_label, ''),
    'target_entity_type', COALESCE(p_target_type, ''),
    'target_entity_id', COALESCE(p_target_id, ''),
    'before_state', COALESCE(p_before, 'null'::jsonb),
    'after_state', COALESCE(p_after, 'null'::jsonb),
    'reason', COALESCE(p_reason, ''),
    'created_at', pg_catalog.to_char(v_now AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"')
  )::TEXT;

  v_hash := public.sha256_hex(v_payload);

  INSERT INTO public.audit_logs (
    seq_num, actor_user_id, actor_name, actor_role, action_type, action_label,
    target_entity_type, target_entity_id, before_state, after_state, reason,
    previous_hash, tamper_seal_hash, created_at
  ) VALUES (
    v_seq, p_actor_id, p_actor_name, p_actor_role, p_action_type, p_action_label,
    p_target_type, p_target_id, p_before, p_after, p_reason,
    v_prev_hash, v_hash, v_now
  );
END;
$$;

REVOKE ALL ON FUNCTION public.write_audit_log(UUID, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, JSONB, JSONB, TEXT) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.verify_audit_log_chain()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_rec RECORD;
  v_expected_prev TEXT := 'GENESIS';
  v_expected_payload TEXT;
  v_expected_hash TEXT;
  v_checked INTEGER := 0;
BEGIN
  IF auth.uid() IS NULL OR NOT public.has_admin_role(ARRAY['SUPER_ADMIN']::public.admin_role[]) THEN
    RAISE EXCEPTION 'Unauthorized: Only Super Admin can verify the audit chain.';
  END IF;

  FOR v_rec IN
    SELECT * FROM public.audit_logs ORDER BY seq_num ASC
  LOOP
    v_checked := v_checked + 1;

    IF v_rec.previous_hash IS DISTINCT FROM v_expected_prev THEN
      RETURN pg_catalog.jsonb_build_object(
        'valid', FALSE,
        'checked_count', v_checked,
        'broken_seq_num', v_rec.seq_num,
        'reason', 'Broken predecessor hash link.'
      );
    END IF;

    v_expected_payload := pg_catalog.jsonb_build_object(
      'seq_num', v_rec.seq_num,
      'previous_hash', v_rec.previous_hash,
      'actor_user_id', COALESCE(v_rec.actor_user_id::TEXT, ''),
      'actor_name', COALESCE(v_rec.actor_name, ''),
      'actor_role', COALESCE(v_rec.actor_role, ''),
      'action_type', COALESCE(v_rec.action_type, ''),
      'action_label', COALESCE(v_rec.action_label, ''),
      'target_entity_type', COALESCE(v_rec.target_entity_type, ''),
      'target_entity_id', COALESCE(v_rec.target_entity_id, ''),
      'before_state', COALESCE(v_rec.before_state, 'null'::jsonb),
      'after_state', COALESCE(v_rec.after_state, 'null'::jsonb),
      'reason', COALESCE(v_rec.reason, ''),
      'created_at', pg_catalog.to_char(v_rec.created_at AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"')
    )::TEXT;

    v_expected_hash := public.sha256_hex(v_expected_payload);

    IF v_rec.tamper_seal_hash IS DISTINCT FROM v_expected_hash THEN
      RETURN pg_catalog.jsonb_build_object(
        'valid', FALSE,
        'checked_count', v_checked,
        'broken_seq_num', v_rec.seq_num,
        'reason', 'Audit record content hash mismatch.'
      );
    END IF;

    v_expected_prev := v_rec.tamper_seal_hash;
  END LOOP;

  RETURN pg_catalog.jsonb_build_object('valid', TRUE, 'checked_count', v_checked);
END;
$$;

REVOKE ALL ON FUNCTION public.verify_audit_log_chain() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.verify_audit_log_chain() TO authenticated;

-- ----------------------------------------------------------------------------
-- C3 & C4: Single Authoritative Delivery Workflow, Standardized Lock Order
--          (orders -> deliveries), and Complete Cancellation Settlement/History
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

  -- Look up order_id first, then ALWAYS lock orders BEFORE deliveries (deadlock-free)
  SELECT order_id INTO v_order_id FROM public.deliveries WHERE id = p_delivery_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Delivery record not found.';
  END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = v_order_id FOR UPDATE;
  SELECT * INTO v_delivery FROM public.deliveries WHERE id = p_delivery_id FOR UPDATE;

  IF v_order.order_status = 'CANCELLED'::public.order_status AND p_new_status <> 'RETURNED'::public.delivery_status THEN
    RAISE EXCEPTION 'Cannot update delivery for a cancelled order.';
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

  -- Synchronize order delivery_status AND corresponding order_status milestone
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
  v_new_payment_status public.payment_status;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF pg_catalog.btrim(COALESCE(p_reason, '')) = '' THEN
    RAISE EXCEPTION 'Cancellation reason is mandatory.';
  END IF;

  -- Lock order FIRST, then delivery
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

  UPDATE public.orders
  SET order_status = 'CANCELLED',
      delivery_status = CASE WHEN delivery_status <> 'NOT_ASSIGNED'::public.delivery_status THEN 'RETURNED'::public.delivery_status ELSE delivery_status END,
      cancellation_reason = pg_catalog.btrim(p_reason)
  WHERE id = p_order_id;

  -- Synchronize delivery AND insert delivery_status_history when delivery changes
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

  -- Retain any settled money in payment_transactions; void only if amount_paid = 0
  v_new_payment_status := public.recompute_order_payment_totals(p_order_id);

  INSERT INTO public.order_status_history (
    order_id, status_type, from_status, to_status, title, description, notes, actor_id, actor_name
  ) VALUES (
    p_order_id, 'ORDER', v_order.order_status::TEXT, 'CANCELLED',
    'Order Cancelled',
    CASE
      WHEN v_order.amount_paid > 0 THEN 'Order cancelled. Settled amount ₹' || v_order.amount_paid::TEXT || ' retained in ledger for refund settlement.'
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
    pg_catalog.jsonb_build_object('order_status', v_order.order_status, 'amount_paid', v_order.amount_paid),
    pg_catalog.jsonb_build_object('order_status', 'CANCELLED', 'payment_status', v_new_payment_status),
    p_reason
  );

  RETURN pg_catalog.jsonb_build_object(
    'success', TRUE,
    'order_code', v_order.order_code,
    'payment_status', v_new_payment_status,
    'refundable_amount', v_order.amount_paid
  );
END;
$$;

-- ----------------------------------------------------------------------------
-- C8: Neutralize Unverified Business Placeholders & Unsupported Legal Claims
-- ----------------------------------------------------------------------------
UPDATE public.business_settings
SET legal_entity_name = 'YOG MILK',
    fssai_license_number = 'PENDING_CONFIGURATION',
    central_hub_address = 'PENDING_CONFIGURATION',
    operational_phone = 'PENDING_CONFIGURATION',
    escalation_email = 'PENDING_CONFIGURATION',
    invoice_return_memo = 'Non-GST Commercial Invoice / Delivery Memo.'
WHERE id = 1
  AND fssai_license_number = '11524022000189';

-- ----------------------------------------------------------------------------
-- C9: FCM Device Tokens & Razorpay Webhook Settlement Readiness
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.device_tokens (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  fcm_token TEXT NOT NULL UNIQUE,
  platform TEXT NOT NULL CHECK (platform IN ('ANDROID', 'IOS', 'WEB')),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  last_seen_at TIMESTAMPTZ NOT NULL DEFAULT pg_catalog.now(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT pg_catalog.now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT pg_catalog.now()
);

CREATE INDEX IF NOT EXISTS idx_device_tokens_user_active ON public.device_tokens(user_id) WHERE is_active = TRUE;

CREATE TRIGGER trg_device_tokens_updated_at
  BEFORE UPDATE ON public.device_tokens
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.device_tokens ENABLE ROW LEVEL SECURITY;

CREATE POLICY "device_tokens_own_all"
  ON public.device_tokens FOR ALL
  TO authenticated
  USING (user_id = auth.uid() OR public.is_admin_staff())
  WITH CHECK (user_id = auth.uid());

CREATE OR REPLACE FUNCTION public.register_device_token(
  p_fcm_token TEXT,
  p_platform TEXT DEFAULT 'ANDROID'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF pg_catalog.btrim(COALESCE(p_fcm_token, '')) = '' THEN
    RAISE EXCEPTION 'FCM token is required.';
  END IF;

  INSERT INTO public.device_tokens (user_id, fcm_token, platform, is_active, last_seen_at)
  VALUES (auth.uid(), pg_catalog.btrim(p_fcm_token), p_platform, TRUE, pg_catalog.now())
  ON CONFLICT (fcm_token) DO UPDATE SET
    user_id = auth.uid(),
    platform = EXCLUDED.platform,
    is_active = TRUE,
    last_seen_at = pg_catalog.now();

  RETURN pg_catalog.jsonb_build_object('success', TRUE);
END;
$$;

CREATE OR REPLACE FUNCTION public.deactivate_device_token(p_fcm_token TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  UPDATE public.device_tokens
  SET is_active = FALSE
  WHERE fcm_token = pg_catalog.btrim(p_fcm_token)
    AND user_id = auth.uid();

  RETURN pg_catalog.jsonb_build_object('success', TRUE);
END;
$$;

REVOKE ALL ON FUNCTION public.register_device_token(TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.register_device_token(TEXT, TEXT) TO authenticated;
REVOKE ALL ON FUNCTION public.deactivate_device_token(TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.deactivate_device_token(TEXT) TO authenticated;

-- Trusted server-side Razorpay webhook processor (service_role only)
CREATE OR REPLACE FUNCTION public.process_razorpay_payment_event(
  p_event_id TEXT,
  p_event_type TEXT,
  p_payload_hash TEXT,
  p_order_id UUID,
  p_provider_order_id TEXT,
  p_provider_payment_id TEXT,
  p_amount NUMERIC,
  p_success BOOLEAN
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_payment public.payments%ROWTYPE;
  v_new_status public.payment_status;
BEGIN
  IF pg_catalog.current_setting('role', true) <> 'service_role' THEN
    RAISE EXCEPTION 'Forbidden: Webhook processor may only be invoked by trusted service_role.';
  END IF;

  INSERT INTO public.payment_webhook_events (event_id, event_type, payload_hash, status)
  VALUES (p_event_id, p_event_type, p_payload_hash, 'PROCESSED')
  ON CONFLICT (event_id) DO NOTHING;

  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object('success', TRUE, 'idempotent_skip', TRUE);
  END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found for Razorpay webhook.';
  END IF;

  SELECT * INTO v_payment FROM public.payments WHERE order_id = p_order_id FOR UPDATE;

  IF p_success THEN
    INSERT INTO public.payment_transactions (
      payment_id, order_id, retailer_id, tx_type, amount, payment_method, tx_status,
      provider_payment_id, recorded_by_admin_name, notes
    ) VALUES (
      v_payment.id, p_order_id, v_order.retailer_id, 'PAYMENT', p_amount, 'ONLINE', 'PAID',
      p_provider_payment_id, 'Razorpay Webhook', 'Verified gateway payment ' || p_provider_payment_id
    );

    UPDATE public.payments
    SET provider_order_id = p_provider_order_id,
        provider_payment_id = p_provider_payment_id
    WHERE id = v_payment.id;

    v_new_status := public.recompute_order_payment_totals(p_order_id);
  ELSE
    INSERT INTO public.payment_transactions (
      payment_id, order_id, retailer_id, tx_type, amount, payment_method, tx_status,
      provider_payment_id, recorded_by_admin_name, notes
    ) VALUES (
      v_payment.id, p_order_id, v_order.retailer_id, 'PAYMENT', p_amount, 'ONLINE', 'FAILED',
      p_provider_payment_id, 'Razorpay Webhook', 'Failed gateway attempt'
    );
    v_new_status := v_order.payment_status;
  END IF;

  RETURN pg_catalog.jsonb_build_object('success', TRUE, 'payment_status', v_new_status);
END;
$$;

REVOKE ALL ON FUNCTION public.process_razorpay_payment_event(TEXT, TEXT, TEXT, UUID, TEXT, TEXT, NUMERIC, BOOLEAN) FROM PUBLIC, anon, authenticated;
