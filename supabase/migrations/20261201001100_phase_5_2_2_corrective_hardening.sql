-- ============================================================================
-- YOG MILK — Migration 11: Phase 5.2.2 Razorpay Lifecycle & Integrity Hardening
-- ============================================================================
-- Forward-only corrective migration preserving 000100–001000 intact.
-- Addresses Phase 5.2.2:
--   1. Existing-data preflight before unique index verification
--   2. Selective payment_transactions immutability (allows FAILED -> PAID upgrade
--      by service_role ONLY; blocks DELETE and all PAID/REFUNDED mutations)
--   3. Append-only payment_webhook_events trigger + payload/event_type conflict check
--   4. Unambiguous p_amount_paise BIGINT contract (drops stale NUMERIC overload)
--   5. Full Razorpay FAILED -> CAPTURED upgrade lifecycle without duplicate rows
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Existing-Data Preflight Checks (Fail Safely on Pre-Existing Duplicates)
-- ----------------------------------------------------------------------------
DO $$
DECLARE
  v_dup_pay_ids TEXT;
  v_dup_ord_ids TEXT;
BEGIN
  SELECT pg_catalog.string_agg(provider_payment_id, ', ') INTO v_dup_pay_ids
  FROM (
    SELECT provider_payment_id
    FROM public.payment_transactions
    WHERE provider_payment_id IS NOT NULL
    GROUP BY provider_payment_id
    HAVING COUNT(*) > 1
  ) t;

  IF v_dup_pay_ids IS NOT NULL THEN
    RAISE EXCEPTION 'Preflight failed: Duplicate provider_payment_id values exist (%). Manual reconciliation required.', v_dup_pay_ids;
  END IF;

  SELECT pg_catalog.string_agg(provider_order_id, ', ') INTO v_dup_ord_ids
  FROM (
    SELECT provider_order_id
    FROM public.payments
    WHERE provider_order_id IS NOT NULL
    GROUP BY provider_order_id
    HAVING COUNT(*) > 1
  ) o;

  IF v_dup_ord_ids IS NOT NULL THEN
    RAISE EXCEPTION 'Preflight failed: Duplicate provider_order_id values exist (%). Manual reconciliation required.', v_dup_ord_ids;
  END IF;
END;
$$;

CREATE UNIQUE INDEX IF NOT EXISTS uq_payments_provider_order_id
  ON public.payments(provider_order_id)
  WHERE provider_order_id IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS uq_payment_tx_provider_payment_global
  ON public.payment_transactions(provider_payment_id)
  WHERE provider_payment_id IS NOT NULL;

-- ----------------------------------------------------------------------------
-- 2. Selective Immutability for payment_transactions & Append-Only Webhooks
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.protect_payment_transactions_immutability()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'Table payment_transactions does not allow DELETE operations.';
  END IF;

  IF NOT public.is_service_role_context() THEN
    RAISE EXCEPTION 'Table payment_transactions cannot be updated directly by non-service roles.';
  END IF;

  -- Only a FAILED online payment row may be upgraded to PAID, with all core fields immutable
  IF OLD.tx_status <> 'FAILED'::public.payment_status
     OR NEW.tx_status <> 'PAID'::public.payment_status THEN
    RAISE EXCEPTION 'Only FAILED -> PAID transaction upgrades are permitted (attempted % -> %).', OLD.tx_status, NEW.tx_status;
  END IF;

  IF NEW.id IS DISTINCT FROM OLD.id
     OR NEW.payment_id IS DISTINCT FROM OLD.payment_id
     OR NEW.order_id IS DISTINCT FROM OLD.order_id
     OR NEW.retailer_id IS DISTINCT FROM OLD.retailer_id
     OR NEW.tx_type IS DISTINCT FROM OLD.tx_type
     OR NEW.amount IS DISTINCT FROM OLD.amount
     OR NEW.payment_method IS DISTINCT FROM OLD.payment_method
     OR NEW.provider_payment_id IS DISTINCT FROM OLD.provider_payment_id
     OR NEW.receipt_number IS DISTINCT FROM OLD.receipt_number
     OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
    RAISE EXCEPTION 'Immutable financial fields on payment_transactions cannot be modified during upgrade.';
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.protect_payment_transactions_immutability() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_payment_tx_immutable ON public.payment_transactions;
CREATE TRIGGER trg_payment_tx_immutable
  BEFORE UPDATE OR DELETE ON public.payment_transactions
  FOR EACH ROW
  EXECUTE FUNCTION public.protect_payment_transactions_immutability();

DROP TRIGGER IF EXISTS trg_webhook_events_immutable ON public.payment_webhook_events;
CREATE TRIGGER trg_webhook_events_immutable
  BEFORE UPDATE OR DELETE ON public.payment_webhook_events
  FOR EACH ROW
  EXECUTE FUNCTION public.prevent_append_only_mutation();

-- ----------------------------------------------------------------------------
-- 3. Harden paise_to_rupees(BIGINT) Upper Bound for NUMERIC(10,2) Safety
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

  -- Prevent NUMERIC(10,2) overflow (max 99,999,999.99 INR = 9,999,999,999 paise)
  IF p_paise > 9999999999 THEN
    RAISE EXCEPTION 'Amount in paise (%) exceeds supported maximum.', p_paise;
  END IF;

  RETURN pg_catalog.round((p_paise::NUMERIC / 100.00), 2);
END;
$$;

REVOKE ALL ON FUNCTION public.paise_to_rupees(BIGINT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.paise_to_rupees(BIGINT) TO authenticated, service_role;

-- ----------------------------------------------------------------------------
-- 4. Remove Stale NUMERIC Overload & Implement p_amount_paise BIGINT Contract
-- ----------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.process_razorpay_payment_event(TEXT, TEXT, TEXT, UUID, TEXT, TEXT, NUMERIC, BOOLEAN, TEXT);

CREATE OR REPLACE FUNCTION public.process_razorpay_payment_event(
  p_event_id TEXT,
  p_event_type TEXT,
  p_payload_hash TEXT,
  p_order_id UUID,
  p_provider_order_id TEXT,
  p_provider_payment_id TEXT,
  p_amount_paise BIGINT,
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
  v_payload_hash TEXT := pg_catalog.btrim(COALESCE(p_payload_hash, ''));
  v_prov_ord TEXT := pg_catalog.btrim(COALESCE(p_provider_order_id, ''));
  v_prov_pay TEXT := pg_catalog.btrim(COALESCE(p_provider_payment_id, ''));
  v_amount_rupees NUMERIC(10,2);
  v_order public.orders%ROWTYPE;
  v_payment public.payments%ROWTYPE;
  v_existing_evt public.payment_webhook_events%ROWTYPE;
  v_existing_tx public.payment_transactions%ROWTYPE;
  v_remaining NUMERIC(10,2);
  v_new_status public.payment_status;
BEGIN
  IF NOT public.is_service_role_context() THEN
    RAISE EXCEPTION 'Forbidden: Webhook processor may only be invoked by trusted service_role.';
  END IF;

  IF v_event_id = '' OR v_payload_hash = '' OR v_prov_ord = '' OR v_prov_pay = '' THEN
    RAISE EXCEPTION 'Missing required Razorpay event_id, payload_hash, provider_order_id, or provider_payment_id.';
  END IF;

  -- Strict event_type vs p_success consistency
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

  -- Unambiguous paise-to-rupees conversion (rejects NULL, <= 0, and overflow)
  v_amount_rupees := public.paise_to_rupees(p_amount_paise);

  -- Lock order & payment first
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

  IF v_payment.provider_order_id IS NULL THEN
    RAISE EXCEPTION 'Razorpay order ID has not been pre-registered for order %.', v_order.order_code;
  END IF;

  IF v_payment.provider_order_id IS DISTINCT FROM v_prov_ord THEN
    RAISE EXCEPTION 'Razorpay provider_order_id mismatch for order %.', v_order.order_code;
  END IF;

  -- Webhook Event ID & Payload Integrity Check
  INSERT INTO public.payment_webhook_events (event_id, event_type, payload_hash, status)
  VALUES (v_event_id, p_event_type, v_payload_hash, 'PROCESSED')
  ON CONFLICT (event_id) DO NOTHING;

  IF NOT FOUND THEN
    SELECT * INTO v_existing_evt
    FROM public.payment_webhook_events
    WHERE event_id = v_event_id
    FOR UPDATE;

    IF v_existing_evt.event_type IS DISTINCT FROM p_event_type
       OR v_existing_evt.payload_hash IS DISTINCT FROM v_payload_hash THEN
      RAISE EXCEPTION 'Conflicting duplicate webhook event_id %: event_type or payload_hash mismatch.', v_event_id;
    END IF;

    RETURN pg_catalog.jsonb_build_object('success', TRUE, 'idempotent_skip', TRUE, 'reason', 'duplicate_event_id');
  END IF;

  -- Lock existing transaction for this provider_payment_id if present
  SELECT * INTO v_existing_tx
  FROM public.payment_transactions
  WHERE provider_payment_id = v_prov_pay
  FOR UPDATE;

  IF FOUND THEN
    -- Different order or different amount -> ALWAYS reject
    IF v_existing_tx.order_id IS DISTINCT FROM p_order_id OR v_existing_tx.amount IS DISTINCT FROM v_amount_rupees THEN
      RAISE EXCEPTION 'Provider payment ID % conflicts with existing transaction (order/amount mismatch).', v_prov_pay;
    END IF;

    IF v_existing_tx.tx_status = 'PAID'::public.payment_status THEN
      IF NOT p_success THEN
        RAISE EXCEPTION 'Cannot downgrade PAID transaction % to FAILED.', v_prov_pay;
      END IF;
      RETURN pg_catalog.jsonb_build_object('success', TRUE, 'idempotent_skip', TRUE, 'reason', 'duplicate_provider_payment_id');
    ELSIF v_existing_tx.tx_status = 'FAILED'::public.payment_status THEN
      IF NOT p_success THEN
        RETURN pg_catalog.jsonb_build_object('success', TRUE, 'idempotent_skip', TRUE, 'reason', 'duplicate_failed_payment_id');
      END IF;

      -- Legitimate FAILED -> CAPTURED upgrade
      v_remaining := v_order.total_payable - v_order.amount_paid;
      IF v_remaining <= 0 THEN
        RAISE EXCEPTION 'Order % has no remaining payable balance.', v_order.order_code;
      END IF;

      IF v_amount_rupees <> v_remaining THEN
        RAISE EXCEPTION 'Payment amount % does not match exact remaining balance % for order %.', v_amount_rupees, v_remaining, v_order.order_code;
      END IF;

      UPDATE public.payment_transactions
      SET tx_status = 'PAID'::public.payment_status,
          recorded_by_admin_name = 'Razorpay Webhook',
          notes = COALESCE(notes || ' | ', '') || 'Upgraded FAILED -> PAID via ' || p_event_type || ' (' || v_prov_pay || ')'
      WHERE id = v_existing_tx.id;

      UPDATE public.payments
      SET provider_payment_id = v_prov_pay
      WHERE id = v_payment.id;

      v_new_status := public.recompute_order_payment_totals(p_order_id);

      INSERT INTO public.order_status_history (
        order_id, status_type, from_status, to_status, title, description, actor_name
      ) VALUES (
        p_order_id, 'PAYMENT', v_order.payment_status::TEXT, v_new_status::TEXT,
        'Online Payment Captured (Upgraded)',
        'Razorpay payment ₹' || v_amount_rupees::TEXT || ' upgraded from FAILED to PAID (' || v_prov_pay || ').',
        'Razorpay Webhook'
      );

      RETURN pg_catalog.jsonb_build_object('success', TRUE, 'upgraded_from_failed', TRUE, 'payment_status', v_new_status);
    ELSE
      RAISE EXCEPTION 'Unsupported existing transaction status % for provider_payment_id %.', v_existing_tx.tx_status, v_prov_pay;
    END IF;
  END IF;

  -- No existing transaction for v_prov_pay
  IF p_success THEN
    v_remaining := v_order.total_payable - v_order.amount_paid;
    IF v_remaining <= 0 THEN
      RAISE EXCEPTION 'Order % has no remaining payable balance.', v_order.order_code;
    END IF;

    IF v_amount_rupees <> v_remaining THEN
      RAISE EXCEPTION 'Payment amount % does not match exact remaining balance % for order %.', v_amount_rupees, v_remaining, v_order.order_code;
    END IF;

    INSERT INTO public.payment_transactions (
      payment_id, order_id, retailer_id, tx_type, amount, payment_method, tx_status,
      provider_payment_id, recorded_by_admin_name, notes
    ) VALUES (
      v_payment.id, p_order_id, v_order.retailer_id, 'PAYMENT', v_amount_rupees, 'ONLINE', 'PAID',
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
      'Razorpay payment ₹' || v_amount_rupees::TEXT || ' captured (' || v_prov_pay || ').',
      'Razorpay Webhook'
    );
  ELSE
    INSERT INTO public.payment_transactions (
      payment_id, order_id, retailer_id, tx_type, amount, payment_method, tx_status,
      provider_payment_id, recorded_by_admin_name, notes
    ) VALUES (
      v_payment.id, p_order_id, v_order.retailer_id, 'PAYMENT', v_amount_rupees, 'ONLINE', 'FAILED',
      v_prov_pay, 'Razorpay Webhook', 'Failed gateway attempt (' || p_event_type || ')'
    );
    v_new_status := v_order.payment_status;
  END IF;

  RETURN pg_catalog.jsonb_build_object('success', TRUE, 'payment_status', v_new_status);
END;
$$;

REVOKE ALL ON FUNCTION public.process_razorpay_payment_event(TEXT, TEXT, TEXT, UUID, TEXT, TEXT, BIGINT, BOOLEAN, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.process_razorpay_payment_event(TEXT, TEXT, TEXT, UUID, TEXT, TEXT, BIGINT, BOOLEAN, TEXT) TO service_role;
