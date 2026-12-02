-- ============================================================================
-- YOG MILK — Migration 10: Phase 5.2.1 Corrective Database Hardening
-- ============================================================================
-- Forward-only migration preserving 000100–000900 intact.
-- Addresses Phase 5.2.1 Fixes:
--   1. Razorpay event_type vs p_success strict consistency
--   2. Exact amount validation (no unexpected underpayment) + paise_to_rupees()
--   3. Mandatory pre-registered provider_order_id + unique constraint
--   4. Global provider_payment_id uniqueness & idempotency (PAID + FAILED)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Fix 2 helper: Exact paise-to-rupees NUMERIC(10,2) conversion
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.paise_to_rupees(p_paise BIGINT)
RETURNS NUMERIC(10,2)
LANGUAGE plpgsql
IMMUTABLE
SET search_path = ''
AS $$
BEGIN
  IF p_paise IS NULL OR p_paise <= 0 THEN
    RAISE EXCEPTION 'Amount in paise must be strictly positive.';
  END IF;
  RETURN pg_catalog.round((p_paise::NUMERIC / 100.00), 2);
END;
$$;

REVOKE ALL ON FUNCTION public.paise_to_rupees(BIGINT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.paise_to_rupees(BIGINT) TO authenticated, service_role;

-- ----------------------------------------------------------------------------
-- Fix 3: Unique constraint on payments.provider_order_id + Hardened Registration
-- ----------------------------------------------------------------------------
CREATE UNIQUE INDEX IF NOT EXISTS uq_payments_provider_order_id
  ON public.payments(provider_order_id)
  WHERE provider_order_id IS NOT NULL;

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
  v_payment public.payments%ROWTYPE;
  v_prov_ord TEXT := pg_catalog.btrim(COALESCE(p_provider_order_id, ''));
BEGIN
  IF NOT public.is_service_role_context() THEN
    RAISE EXCEPTION 'Forbidden: Only service_role can register Razorpay order references.';
  END IF;

  IF v_prov_ord = '' THEN
    RAISE EXCEPTION 'provider_order_id is required.';
  END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found.';
  END IF;

  IF v_order.order_status = 'CANCELLED'::public.order_status THEN
    RAISE EXCEPTION 'Cannot register Razorpay order for a cancelled order.';
  END IF;

  IF v_order.payment_status IN ('PAID'::public.payment_status, 'VOIDED'::public.payment_status, 'REFUNDED'::public.payment_status) THEN
    RAISE EXCEPTION 'Order % is not eligible for online payment registration (status: %).', v_order.order_code, v_order.payment_status;
  END IF;

  SELECT * INTO v_payment FROM public.payments WHERE order_id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Payment record not found for order %.', v_order.order_code;
  END IF;

  IF v_payment.provider_order_id IS NOT NULL THEN
    IF v_payment.provider_order_id = v_prov_ord THEN
      RETURN pg_catalog.jsonb_build_object(
        'success', TRUE,
        'idempotent_skip', TRUE,
        'order_id', p_order_id,
        'provider_order_id', v_prov_ord
      );
    ELSE
      RAISE EXCEPTION 'Order % already has a different registered Razorpay order ID (%).', v_order.order_code, v_payment.provider_order_id;
    END IF;
  END IF;

  UPDATE public.payments
  SET provider_order_id = v_prov_ord
  WHERE id = v_payment.id;

  RETURN pg_catalog.jsonb_build_object(
    'success', TRUE,
    'order_id', p_order_id,
    'provider_order_id', v_prov_ord
  );
END;
$$;

REVOKE ALL ON FUNCTION public.register_razorpay_order(UUID, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.register_razorpay_order(UUID, TEXT) TO service_role;

-- ----------------------------------------------------------------------------
-- Fix 4: Global provider_payment_id Uniqueness Across All Transaction Statuses
-- ----------------------------------------------------------------------------
DROP INDEX IF EXISTS public.uq_payment_tx_provider_id;
CREATE UNIQUE INDEX IF NOT EXISTS uq_payment_tx_provider_payment_global
  ON public.payment_transactions(provider_payment_id)
  WHERE provider_payment_id IS NOT NULL;

-- ----------------------------------------------------------------------------
-- Fixes 1, 2, 3, 4: Hardened Razorpay Webhook Event Processor
-- ----------------------------------------------------------------------------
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
  v_event_id TEXT := pg_catalog.btrim(COALESCE(p_event_id, ''));
  v_prov_ord TEXT := pg_catalog.btrim(COALESCE(p_provider_order_id, ''));
  v_prov_pay TEXT := pg_catalog.btrim(COALESCE(p_provider_payment_id, ''));
  v_order public.orders%ROWTYPE;
  v_payment public.payments%ROWTYPE;
  v_existing_tx public.payment_transactions%ROWTYPE;
  v_remaining NUMERIC(10,2);
  v_new_status public.payment_status;
BEGIN
  IF NOT public.is_service_role_context() THEN
    RAISE EXCEPTION 'Forbidden: Webhook processor may only be invoked by trusted service_role.';
  END IF;

  IF v_event_id = '' OR v_prov_ord = '' OR v_prov_pay = '' THEN
    RAISE EXCEPTION 'Missing required Razorpay event_id, provider_order_id, or provider_payment_id.';
  END IF;

  -- Fix 1: Strict event_type vs p_success consistency
  IF p_event_type IN ('payment.captured', 'order.paid') THEN
    IF p_success IS DISTINCT FROM TRUE THEN
      RAISE EXCEPTION 'Inconsistent webhook payload: event % requires p_success = TRUE.', p_event_type;
    END IF;
  ELSIF p_event_type = 'payment.failed' THEN
    IF p_success IS DISTINCT FROM FALSE THEN
      RAISE EXCEPTION 'Inconsistent webhook payload: event payment.failed requires p_success = FALSE.';
    END IF;
  ELSE
    RAISE EXCEPTION 'Unsupported Razorpay event_type: %.', COALESCE(p_event_type, 'NULL');
  END IF;

  IF pg_catalog.upper(COALESCE(p_currency, '')) <> 'INR' THEN
    RAISE EXCEPTION 'Unsupported currency %. Expected INR.', COALESCE(p_currency, 'NULL');
  END IF;

  -- Fix 2: Strict numeric precision (max 2 decimal places) & positive check
  IF p_amount IS NULL OR p_amount <= 0 OR p_amount <> pg_catalog.round(p_amount, 2) THEN
    RAISE EXCEPTION 'Invalid payment amount %. Must be positive with at most 2 decimal places.', p_amount;
  END IF;

  -- Lock order & payment FIRST so validation errors roll back event_id too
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

  -- Fix 3: Require pre-registered provider_order_id (webhook cannot invent initial binding)
  IF v_payment.provider_order_id IS NULL THEN
    RAISE EXCEPTION 'Razorpay order ID has not been pre-registered for order %.', v_order.order_code;
  END IF;

  IF v_payment.provider_order_id IS DISTINCT FROM v_prov_ord THEN
    RAISE EXCEPTION 'Razorpay provider_order_id mismatch for order %.', v_order.order_code;
  END IF;

  -- Idempotency check 1: event_id
  INSERT INTO public.payment_webhook_events (event_id, event_type, payload_hash, status)
  VALUES (v_event_id, p_event_type, COALESCE(p_payload_hash, ''), 'PROCESSED')
  ON CONFLICT (event_id) DO NOTHING;

  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object('success', TRUE, 'idempotent_skip', TRUE, 'reason', 'duplicate_event_id');
  END IF;

  -- Fix 4: Global provider_payment_id idempotency & conflict check (both PAID and FAILED)
  SELECT * INTO v_existing_tx
  FROM public.payment_transactions
  WHERE provider_payment_id = v_prov_pay
  LIMIT 1;

  IF FOUND THEN
    IF v_existing_tx.order_id IS DISTINCT FROM p_order_id
       OR v_existing_tx.amount IS DISTINCT FROM p_amount
       OR v_existing_tx.tx_status IS DISTINCT FROM (CASE WHEN p_success THEN 'PAID'::public.payment_status ELSE 'FAILED'::public.payment_status END) THEN
      RAISE EXCEPTION 'Provider payment ID % conflicts with an existing transaction.', v_prov_pay;
    END IF;

    RETURN pg_catalog.jsonb_build_object('success', TRUE, 'idempotent_skip', TRUE, 'reason', 'duplicate_provider_payment_id');
  END IF;

  IF p_success THEN
    v_remaining := v_order.total_payable - v_order.amount_paid;
    IF v_remaining <= 0 THEN
      RAISE EXCEPTION 'Order % has no remaining payable balance.', v_order.order_code;
    END IF;

    -- Fix 2: Exact expected outstanding amount required (no unexpected underpayment or overpayment)
    IF p_amount <> v_remaining THEN
      RAISE EXCEPTION 'Payment amount % does not match exact remaining balance % for order %.', p_amount, v_remaining, v_order.order_code;
    END IF;

    INSERT INTO public.payment_transactions (
      payment_id, order_id, retailer_id, tx_type, amount, payment_method, tx_status,
      provider_payment_id, recorded_by_admin_name, notes
    ) VALUES (
      v_payment.id, p_order_id, v_order.retailer_id, 'PAYMENT', p_amount, 'ONLINE', 'PAID',
      v_prov_pay, 'Razorpay Webhook', 'Verified gateway payment (' || p_event_type || ') ' || v_prov_pay
    );

    UPDATE public.payments
    SET provider_payment_id = v_prov_pay
    WHERE id = v_payment.id;

    v_new_status := public.recompute_order_payment_totals(p_order_id);

    INSERT INTO public.order_status_history (
      order_id, status_type, from_status, to_status, title, description, actor_name
    ) VALUES (
      p_order_id, 'PAYMENT', v_order.payment_status::TEXT, v_new_status::TEXT,
      'Online Payment Captured',
      'Razorpay payment ₹' || p_amount::TEXT || ' captured (' || v_prov_pay || ').',
      'Razorpay Webhook'
    );
  ELSE
    INSERT INTO public.payment_transactions (
      payment_id, order_id, retailer_id, tx_type, amount, payment_method, tx_status,
      provider_payment_id, recorded_by_admin_name, notes
    ) VALUES (
      v_payment.id, p_order_id, v_order.retailer_id, 'PAYMENT', p_amount, 'ONLINE', 'FAILED',
      v_prov_pay, 'Razorpay Webhook', 'Failed gateway attempt (' || p_event_type || ')'
    );
    v_new_status := v_order.payment_status;
  END IF;

  RETURN pg_catalog.jsonb_build_object('success', TRUE, 'payment_status', v_new_status);
END;
$$;

REVOKE ALL ON FUNCTION public.process_razorpay_payment_event(TEXT, TEXT, TEXT, UUID, TEXT, TEXT, NUMERIC, BOOLEAN, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.process_razorpay_payment_event(TEXT, TEXT, TEXT, UUID, TEXT, TEXT, NUMERIC, BOOLEAN, TEXT) TO service_role;
