-- ============================================================================
-- YOG MILK — PROPOSED (NOT IN supabase/migrations/ YET, NOT EXECUTED)
-- Proposed Migration: Business Settings SELECT Exposure Hardening
--
-- Purpose:
--   1. Restrict direct `SELECT` on `public.business_settings` to active admin
--      staff (`public.is_admin_staff()`), preventing authenticated retailers
--      from reading internal operational fields (`updated_by`,
--      `escalation_email`, `dawn_cutoff_buffer_minutes`, etc.).
--   2. Preserve `SUPER_ADMIN`-only `UPDATE` policy.
--   3. Provide a narrowly scoped `v_public_business_info` view (`security_invoker`
--      or `SECURITY DEFINER` getter RPC) exposing only non-sensitive public
--      commercial/invoice branding if required by the Flutter app in Stage 6.6.
-- ============================================================================

DROP POLICY IF EXISTS "business_settings_select_authenticated" ON public.business_settings;
CREATE POLICY "business_settings_select_admin_only"
  ON public.business_settings FOR SELECT
  TO authenticated
  USING (public.is_admin_staff());

-- Narrowly scoped public-facing store/invoice info RPC for authenticated users
-- (avoids exposing updated_by, escalation_email, or internal buffer rules).
CREATE OR REPLACE FUNCTION public.get_public_business_info()
RETURNS TABLE (
  firm_name TEXT,
  legal_entity_name TEXT,
  fssai_license_number TEXT,
  invoice_subtitle TEXT,
  invoice_return_memo TEXT,
  default_delivery_slot TEXT,
  delivery_fee NUMERIC(10,2),
  free_delivery_threshold NUMERIC(10,2),
  cod_max_order_amount NUMERIC(10,2),
  strict_non_gst_compliance BOOLEAN
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    bs.firm_name,
    bs.legal_entity_name,
    bs.fssai_license_number,
    bs.invoice_subtitle,
    bs.invoice_return_memo,
    bs.default_delivery_slot,
    bs.delivery_fee,
    bs.free_delivery_threshold,
    bs.cod_max_order_amount,
    bs.strict_non_gst_compliance
  FROM public.business_settings bs
  WHERE bs.id = 1
    AND auth.uid() IS NOT NULL;
$$;

REVOKE ALL ON FUNCTION public.get_public_business_info() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_public_business_info() TO authenticated;
