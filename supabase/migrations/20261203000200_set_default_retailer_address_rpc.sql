-- P1-06 Corrective Migration (Prepared — Awaiting Approval Before Applying)
-- Provides an atomic, concurrency-safe RPC for switching a retailer's default delivery address
-- without violating uq_retailer_default_address or leaving a retailer with zero defaults.

BEGIN;

CREATE OR REPLACE FUNCTION public.set_default_retailer_address(p_address_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_retailer_id UUID;
  v_target_id UUID;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.' USING ERRCODE = '42501';
  END IF;

  v_retailer_id := public.current_retailer_id();
  IF v_retailer_id IS NULL THEN
    RAISE EXCEPTION 'Authenticated retailer profile not found.' USING ERRCODE = '42501';
  END IF;

  -- Serialize concurrent default switches for this retailer in deterministic row order
  PERFORM 1
  FROM public.retailer_addresses
  WHERE retailer_id = v_retailer_id
  ORDER BY id
  FOR UPDATE;

  SELECT id INTO v_target_id
  FROM public.retailer_addresses
  WHERE id = p_address_id
    AND retailer_id = v_retailer_id;

  IF v_target_id IS NULL THEN
    RAISE EXCEPTION 'Address not found or does not belong to authenticated retailer.'
      USING ERRCODE = '42501';
  END IF;

  UPDATE public.retailer_addresses
  SET is_default = FALSE
  WHERE retailer_id = v_retailer_id
    AND is_default = TRUE
    AND id <> v_target_id;

  UPDATE public.retailer_addresses
  SET is_default = TRUE
  WHERE id = v_target_id
    AND retailer_id = v_retailer_id
    AND is_default IS DISTINCT FROM TRUE;

  RETURN pg_catalog.jsonb_build_object(
    'success', TRUE,
    'address_id', v_target_id
  );
END;
$$;

REVOKE ALL ON FUNCTION public.set_default_retailer_address(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_default_retailer_address(UUID) TO authenticated;

COMMIT;
