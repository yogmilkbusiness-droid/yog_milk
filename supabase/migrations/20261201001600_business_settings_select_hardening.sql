-- ============================================================================
-- YOG MILK — Phase 6.1 Closure: Business Settings SELECT Security Hardening
-- Migration: 20261201001600_business_settings_select_hardening.sql
--
-- Purpose:
--   1. Restrict direct `SELECT` on `public.business_settings` to active admin
--      staff (`public.is_admin_staff()`), preventing authenticated retailers and
--      inactive admins from reading internal operational fields
--      (`central_hub_address`, `operational_phone`, `escalation_email`,
--      `dawn_cutoff_buffer_minutes`, `cod_max_order_amount`, `updated_by`).
--   2. Preserve existing `SUPER_ADMIN`-only `UPDATE` policy
--      (`business_settings_update_super_admin`).
--   3. Provide `public.get_public_business_info()` returning only the verified
--      retailer-facing branding and cart-preview fields (`firm_name`,
--      `legal_entity_name`, `fssai_license_number`, `invoice_subtitle`,
--      `invoice_return_memo`, `default_delivery_slot`, `delivery_fee`,
--      `free_delivery_threshold`, `strict_non_gst_compliance`).
-- ============================================================================

DROP POLICY IF EXISTS "business_settings_select_authenticated" ON public.business_settings;
CREATE POLICY "business_settings_select_admin_only"
  ON public.business_settings FOR SELECT
  TO authenticated
  USING (public.is_admin_staff());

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
    bs.strict_non_gst_compliance
  FROM public.business_settings bs
  WHERE bs.id = 1
    AND auth.uid() IS NOT NULL;
$$;

REVOKE ALL ON FUNCTION public.get_public_business_info() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_public_business_info() TO authenticated;
