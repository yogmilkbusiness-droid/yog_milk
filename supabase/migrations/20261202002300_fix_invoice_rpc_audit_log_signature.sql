-- ============================================================================
-- YOG MILK — YM-014 QA Fix: Align write_audit_log() 10-arg call in Invoice RPCs
-- ============================================================================
-- Fixes PostgreSQL 42883 ("function public.write_audit_log(uuid, unknown, ...)
-- does not exist") discovered during live interactive browser QA on /invoices.
-- ============================================================================

CREATE OR REPLACE FUNCTION public.admin_generate_invoice_for_order(
  p_order_id UUID
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $$
DECLARE
  v_actor_id UUID := auth.uid();
  v_actor_name TEXT;
  v_actor_role TEXT;
  v_order RECORD;
  v_retailer RECORD;
  v_settings RECORD;
  v_existing RECORD;
  v_invoice_id UUID;
  v_invoice_number TEXT;
  v_status public.invoice_status;
  v_amount_received NUMERIC(10,2);
  v_item_count INTEGER := 0;
BEGIN
  IF v_actor_id IS NULL OR NOT public.has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE']::public.admin_role[]) THEN
    RAISE EXCEPTION 'Unauthorized: only Super Admin or Accounts Executive can generate invoices.'
      USING ERRCODE = '42501';
  END IF;

  IF p_order_id IS NULL THEN
    RAISE EXCEPTION 'Order ID is required.' USING ERRCODE = '22023';
  END IF;

  SELECT full_name INTO v_actor_name FROM public.profiles WHERE id = v_actor_id;
  SELECT role::TEXT INTO v_actor_role FROM public.user_roles WHERE user_id = v_actor_id AND is_active = TRUE;
  v_actor_name := COALESCE(v_actor_name, 'Admin Staff');
  v_actor_role := COALESCE(v_actor_role, 'ADMIN');

  SELECT * INTO v_order
  FROM public.orders
  WHERE id = p_order_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found.' USING ERRCODE = 'P0002';
  END IF;

  IF v_order.order_status = 'CANCELLED'::public.order_status THEN
    RAISE EXCEPTION 'Cannot generate an invoice for a cancelled order.' USING ERRCODE = '22023';
  END IF;

  SELECT id, invoice_number INTO v_existing
  FROM public.invoices
  WHERE order_id = p_order_id;

  IF FOUND THEN
    RETURN pg_catalog.jsonb_build_object(
      'success', TRUE,
      'already_exists', TRUE,
      'invoice_id', v_existing.id,
      'invoice_number', v_existing.invoice_number
    );
  END IF;

  SELECT COUNT(*) INTO v_item_count
  FROM public.order_items
  WHERE order_id = p_order_id;

  IF v_item_count = 0 THEN
    RAISE EXCEPTION 'Cannot generate invoice: order has no line items.' USING ERRCODE = '22023';
  END IF;

  SELECT * INTO v_retailer
  FROM public.retailers
  WHERE id = v_order.retailer_id;

  SELECT * INTO v_settings
  FROM public.business_settings
  WHERE id = 1;

  v_invoice_number := public.generate_code('INV', 'public.seq_invoice_number', 5);
  v_amount_received := LEAST(GREATEST(COALESCE(v_order.amount_paid, 0.00), 0.00), v_order.total_payable);
  v_status := CASE
    WHEN v_order.payment_status = 'PAID'::public.payment_status THEN 'PAID'::public.invoice_status
    ELSE 'ISSUED'::public.invoice_status
  END;

  INSERT INTO public.invoices (
    invoice_number,
    order_id,
    retailer_id,
    invoice_date,
    supplier_snapshot,
    retailer_snapshot,
    subtotal,
    delivery_fee,
    total_payable,
    amount_received,
    status,
    is_gst_exempt
  ) VALUES (
    v_invoice_number,
    v_order.id,
    v_order.retailer_id,
    (v_order.placed_at AT TIME ZONE 'Asia/Kolkata')::DATE,
    pg_catalog.jsonb_build_object(
      'firm_name', COALESCE(v_settings.firm_name, 'YOG MILK'),
      'legal_entity_name', v_settings.legal_entity_name,
      'fssai', v_settings.fssai_license_number,
      'address', v_settings.central_hub_address,
      'phone', v_settings.operational_phone,
      'email', v_settings.escalation_email
    ),
    COALESCE(
      v_order.delivery_address_snapshot,
      pg_catalog.jsonb_build_object(
        'business_name', v_retailer.business_name,
        'owner_name', v_retailer.owner_name,
        'phone', v_retailer.phone,
        'area', v_retailer.area,
        'address', v_order.delivery_address,
        'fssai_number', v_retailer.fssai_number
      )
    ),
    v_order.subtotal,
    v_order.delivery_charge,
    v_order.total_payable,
    v_amount_received,
    v_status,
    TRUE
  )
  RETURNING id INTO v_invoice_id;

  INSERT INTO public.invoice_items (
    invoice_id,
    product_id,
    product_name,
    pack_size,
    quantity,
    crate_count,
    unit_price,
    line_total
  )
  SELECT
    v_invoice_id,
    oi.product_id,
    oi.product_name_snapshot,
    oi.pack_size_snapshot,
    oi.quantity,
    oi.crate_count,
    oi.unit_price_snapshot,
    oi.line_total
  FROM public.order_items oi
  WHERE oi.order_id = p_order_id;

  PERFORM public.write_audit_log(
    v_actor_id,
    v_actor_name,
    v_actor_role,
    'INVOICE_GENERATED',
    'Non-GST Commercial Invoice Generated',
    'INVOICE',
    v_invoice_number,
    NULL,
    pg_catalog.jsonb_build_object(
      'invoice_id', v_invoice_id,
      'invoice_number', v_invoice_number,
      'order_id', p_order_id,
      'order_code', v_order.order_code,
      'total_payable', v_order.total_payable
    ),
    'Admin generated non-GST commercial invoice'
  );

  RETURN pg_catalog.jsonb_build_object(
    'success', TRUE,
    'already_exists', FALSE,
    'invoice_id', v_invoice_id,
    'invoice_number', v_invoice_number
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_attach_invoice_pdf(
  p_invoice_id UUID,
  p_pdf_storage_path TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $$
DECLARE
  v_actor_id UUID := auth.uid();
  v_actor_name TEXT;
  v_actor_role TEXT;
  v_inv RECORD;
  v_clean_path TEXT := pg_catalog.btrim(COALESCE(p_pdf_storage_path, ''));
BEGIN
  IF v_actor_id IS NULL OR NOT public.has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE']::public.admin_role[]) THEN
    RAISE EXCEPTION 'Unauthorized: only Super Admin or Accounts Executive can attach invoice PDFs.'
      USING ERRCODE = '42501';
  END IF;

  SELECT full_name INTO v_actor_name FROM public.profiles WHERE id = v_actor_id;
  SELECT role::TEXT INTO v_actor_role FROM public.user_roles WHERE user_id = v_actor_id AND is_active = TRUE;
  v_actor_name := COALESCE(v_actor_name, 'Admin Staff');
  v_actor_role := COALESCE(v_actor_role, 'ADMIN');

  SELECT id, invoice_number, retailer_id, pdf_storage_path
  INTO v_inv
  FROM public.invoices
  WHERE id = p_invoice_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Invoice not found.' USING ERRCODE = 'P0002';
  END IF;

  IF v_clean_path = '' OR v_clean_path NOT LIKE (v_inv.retailer_id::TEXT || '/%.pdf') THEN
    RAISE EXCEPTION 'Invalid invoice PDF storage path. Expected <retailer_id>/<filename>.pdf'
      USING ERRCODE = '22023';
  END IF;

  UPDATE public.invoices
  SET pdf_storage_path = v_clean_path
  WHERE id = p_invoice_id;

  PERFORM public.write_audit_log(
    v_actor_id,
    v_actor_name,
    v_actor_role,
    'INVOICE_PDF_ATTACHED',
    'Invoice PDF Archived to Private Storage',
    'INVOICE',
    v_inv.invoice_number,
    pg_catalog.jsonb_build_object('pdf_storage_path', v_inv.pdf_storage_path),
    pg_catalog.jsonb_build_object('pdf_storage_path', v_clean_path),
    'Attached generated Non-GST commercial invoice PDF'
  );

  RETURN pg_catalog.jsonb_build_object(
    'success', TRUE,
    'invoice_id', v_inv.id,
    'pdf_storage_path', v_clean_path
  );
END;
$$;
