-- ============================================================================
-- YOG MILK — Phase 6 Step 5.1: Retailer Profile Audit & Authorization Hardening
-- Migration: 20261202001700_retailer_profile_audit_and_rls_hardening.sql
--
-- Purpose:
--   1. Introduce SECURITY DEFINER RPC `public.admin_update_retailer_profile(...)`
--      so authorized administrators (`SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE`) can
--      update permitted non-privileged retailer profile fields with:
--        - Server-side role & active-admin verification
--        - Explicit typed parameters (no arbitrary column or JSON updates)
--        - Strict input validation & no-op detection
--        - Atomic hash-chained `public.audit_logs` entry via `write_audit_log()`
--        - Atomic `public.retailer_timeline_events` entry
--   2. Narrow `public.retailers` UPDATE RLS policy so administrative staff
--      cannot bypass the audited RPC via direct client-side `UPDATE`, while
--      preserving legitimate retailer self-service updates (`user_id = auth.uid()`).
--
-- NOTE: Forward-only, idempotent migration. Does NOT alter historical
--       migrations, SELECT/INSERT/DELETE policies, or privileged column triggers.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Narrow `public.retailers` UPDATE RLS Policy
--    - Preserves retailer self-service updates (`user_id = auth.uid()`)
--      guarded by `trg_protect_retailer_cols`.
--    - Blocks direct administrative `UPDATE public.retailers` across all admin
--      roles so admin profile edits must go through `admin_update_retailer_profile()`,
--      status changes through `admin_update_retailer_status()`, etc.
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "retailers_update_own_or_admin" ON public.retailers;
DROP POLICY IF EXISTS "retailers_update_own_only" ON public.retailers;

CREATE POLICY "retailers_update_own_only"
  ON public.retailers FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid() AND NOT public.is_admin_staff())
  WITH CHECK (user_id = auth.uid() AND NOT public.is_admin_staff());

-- ----------------------------------------------------------------------------
-- 2. Audited Administrative Retailer Profile Update RPC
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_update_retailer_profile(
  p_retailer_id UUID,
  p_business_name TEXT DEFAULT NULL,
  p_owner_name TEXT DEFAULT NULL,
  p_phone TEXT DEFAULT NULL,
  p_email TEXT DEFAULT NULL,
  p_email_set BOOLEAN DEFAULT FALSE,
  p_business_type TEXT DEFAULT NULL,
  p_fssai_number TEXT DEFAULT NULL,
  p_fssai_set BOOLEAN DEFAULT FALSE,
  p_shop_address TEXT DEFAULT NULL,
  p_city TEXT DEFAULT NULL,
  p_district TEXT DEFAULT NULL,
  p_district_set BOOLEAN DEFAULT FALSE,
  p_state TEXT DEFAULT NULL,
  p_pincode TEXT DEFAULT NULL,
  p_area TEXT DEFAULT NULL,
  p_delivery_address TEXT DEFAULT NULL,
  p_booth_number TEXT DEFAULT NULL,
  p_booth_set BOOLEAN DEFAULT FALSE,
  p_delivery_slot TEXT DEFAULT NULL,
  p_daily_milk_demand_liters NUMERIC(10,2) DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_actor_name TEXT;
  v_actor_role TEXT;
  v_retailer public.retailers%ROWTYPE;

  v_new_business_name TEXT;
  v_new_owner_name TEXT;
  v_new_phone TEXT;
  v_new_email TEXT;
  v_new_business_type TEXT;
  v_new_fssai_number TEXT;
  v_new_shop_address TEXT;
  v_new_city TEXT;
  v_new_district TEXT;
  v_new_state TEXT;
  v_new_pincode TEXT;
  v_new_area TEXT;
  v_new_delivery_address TEXT;
  v_new_booth_number TEXT;
  v_new_delivery_slot TEXT;
  v_new_daily_milk_demand NUMERIC(10,2);

  v_changed_fields TEXT[] := ARRAY[]::TEXT[];
  v_before JSONB := '{}'::JSONB;
  v_after JSONB := '{}'::JSONB;
BEGIN
  -- 1. Authenticate & authorize strictly at the database boundary
  IF auth.uid() IS NULL OR NOT public.has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE']::public.admin_role[]) THEN
    RAISE EXCEPTION 'Unauthorized: Only SUPER_ADMIN or ACCOUNTS_EXECUTIVE can update retailer profile.'
      USING ERRCODE = '42501';
  END IF;

  IF p_retailer_id IS NULL THEN
    RAISE EXCEPTION 'Retailer ID is required.'
      USING ERRCODE = '22023';
  END IF;

  -- 2. Lock and verify target retailer exists
  SELECT * INTO v_retailer
  FROM public.retailers
  WHERE id = p_retailer_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Retailer not found.'
      USING ERRCODE = 'P0002';
  END IF;

  -- 3. Resolve & validate permitted fields (never touching privileged columns)
  v_new_business_name := CASE
    WHEN p_business_name IS NOT NULL THEN pg_catalog.btrim(p_business_name)
    ELSE v_retailer.business_name
  END;
  IF pg_catalog.length(v_new_business_name) < 2 THEN
    RAISE EXCEPTION 'Business name must be at least 2 characters.' USING ERRCODE = '22023';
  END IF;

  v_new_owner_name := CASE
    WHEN p_owner_name IS NOT NULL THEN pg_catalog.btrim(p_owner_name)
    ELSE v_retailer.owner_name
  END;
  IF pg_catalog.length(v_new_owner_name) < 2 THEN
    RAISE EXCEPTION 'Owner name must be at least 2 characters.' USING ERRCODE = '22023';
  END IF;

  v_new_phone := CASE
    WHEN p_phone IS NOT NULL THEN pg_catalog.btrim(p_phone)
    ELSE v_retailer.phone
  END;
  IF v_new_phone !~ '^\+?[0-9\s-]{8,18}$' THEN
    RAISE EXCEPTION 'Enter a valid phone number (8-18 digits).' USING ERRCODE = '22023';
  END IF;

  v_new_email := CASE
    WHEN p_email_set THEN NULLIF(pg_catalog.btrim(COALESCE(p_email, '')), '')
    ELSE v_retailer.email
  END;
  IF v_new_email IS NOT NULL AND v_new_email !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' THEN
    RAISE EXCEPTION 'Enter a valid email address.' USING ERRCODE = '22023';
  END IF;

  v_new_business_type := CASE
    WHEN p_business_type IS NOT NULL THEN pg_catalog.btrim(p_business_type)
    ELSE v_retailer.business_type
  END;
  IF pg_catalog.length(v_new_business_type) < 2 THEN
    RAISE EXCEPTION 'Business type is required.' USING ERRCODE = '22023';
  END IF;

  v_new_fssai_number := CASE
    WHEN p_fssai_set THEN NULLIF(pg_catalog.btrim(COALESCE(p_fssai_number, '')), '')
    ELSE v_retailer.fssai_number
  END;

  v_new_shop_address := CASE
    WHEN p_shop_address IS NOT NULL THEN pg_catalog.btrim(p_shop_address)
    ELSE v_retailer.shop_address
  END;
  IF pg_catalog.length(v_new_shop_address) < 3 THEN
    RAISE EXCEPTION 'Shop address must be at least 3 characters.' USING ERRCODE = '22023';
  END IF;

  v_new_city := CASE
    WHEN p_city IS NOT NULL THEN pg_catalog.btrim(p_city)
    ELSE v_retailer.city
  END;
  IF pg_catalog.length(v_new_city) < 2 THEN
    RAISE EXCEPTION 'City is required.' USING ERRCODE = '22023';
  END IF;

  v_new_district := CASE
    WHEN p_district_set THEN NULLIF(pg_catalog.btrim(COALESCE(p_district, '')), '')
    ELSE v_retailer.district
  END;

  v_new_state := CASE
    WHEN p_state IS NOT NULL THEN pg_catalog.btrim(p_state)
    ELSE v_retailer.state
  END;
  IF pg_catalog.length(v_new_state) < 2 THEN
    RAISE EXCEPTION 'State is required.' USING ERRCODE = '22023';
  END IF;

  v_new_pincode := CASE
    WHEN p_pincode IS NOT NULL THEN pg_catalog.btrim(p_pincode)
    ELSE v_retailer.pincode
  END;
  IF v_new_pincode !~ '^\d{6}$' THEN
    RAISE EXCEPTION 'Pincode must be a 6-digit number.' USING ERRCODE = '22023';
  END IF;

  v_new_area := CASE
    WHEN p_area IS NOT NULL THEN pg_catalog.btrim(p_area)
    ELSE v_retailer.area
  END;
  IF pg_catalog.length(v_new_area) < 2 THEN
    RAISE EXCEPTION 'Area is required.' USING ERRCODE = '22023';
  END IF;

  v_new_delivery_address := CASE
    WHEN p_delivery_address IS NOT NULL THEN pg_catalog.btrim(p_delivery_address)
    ELSE v_retailer.delivery_address
  END;
  IF pg_catalog.length(v_new_delivery_address) < 3 THEN
    RAISE EXCEPTION 'Delivery address must be at least 3 characters.' USING ERRCODE = '22023';
  END IF;

  v_new_booth_number := CASE
    WHEN p_booth_set THEN NULLIF(pg_catalog.btrim(COALESCE(p_booth_number, '')), '')
    ELSE v_retailer.booth_number
  END;

  v_new_delivery_slot := CASE
    WHEN p_delivery_slot IS NOT NULL THEN pg_catalog.btrim(p_delivery_slot)
    ELSE v_retailer.delivery_slot
  END;
  IF pg_catalog.length(v_new_delivery_slot) < 2 THEN
    RAISE EXCEPTION 'Delivery slot is required.' USING ERRCODE = '22023';
  END IF;

  v_new_daily_milk_demand := COALESCE(p_daily_milk_demand_liters, v_retailer.daily_milk_demand_liters);
  IF v_new_daily_milk_demand < 0 THEN
    RAISE EXCEPTION 'Daily milk demand cannot be negative.' USING ERRCODE = '22023';
  END IF;

  -- 4. Track exact changed fields (diff-only audit payload)
  IF v_new_business_name IS DISTINCT FROM v_retailer.business_name THEN
    v_changed_fields := pg_catalog.array_append(v_changed_fields, 'business_name');
    v_before := v_before || pg_catalog.jsonb_build_object('business_name', v_retailer.business_name);
    v_after := v_after || pg_catalog.jsonb_build_object('business_name', v_new_business_name);
  END IF;
  IF v_new_owner_name IS DISTINCT FROM v_retailer.owner_name THEN
    v_changed_fields := pg_catalog.array_append(v_changed_fields, 'owner_name');
    v_before := v_before || pg_catalog.jsonb_build_object('owner_name', v_retailer.owner_name);
    v_after := v_after || pg_catalog.jsonb_build_object('owner_name', v_new_owner_name);
  END IF;
  IF v_new_phone IS DISTINCT FROM v_retailer.phone THEN
    v_changed_fields := pg_catalog.array_append(v_changed_fields, 'phone');
    v_before := v_before || pg_catalog.jsonb_build_object('phone', v_retailer.phone);
    v_after := v_after || pg_catalog.jsonb_build_object('phone', v_new_phone);
  END IF;
  IF v_new_email IS DISTINCT FROM v_retailer.email THEN
    v_changed_fields := pg_catalog.array_append(v_changed_fields, 'email');
    v_before := v_before || pg_catalog.jsonb_build_object('email', v_retailer.email);
    v_after := v_after || pg_catalog.jsonb_build_object('email', v_new_email);
  END IF;
  IF v_new_business_type IS DISTINCT FROM v_retailer.business_type THEN
    v_changed_fields := pg_catalog.array_append(v_changed_fields, 'business_type');
    v_before := v_before || pg_catalog.jsonb_build_object('business_type', v_retailer.business_type);
    v_after := v_after || pg_catalog.jsonb_build_object('business_type', v_new_business_type);
  END IF;
  IF v_new_fssai_number IS DISTINCT FROM v_retailer.fssai_number THEN
    v_changed_fields := pg_catalog.array_append(v_changed_fields, 'fssai_number');
    v_before := v_before || pg_catalog.jsonb_build_object('fssai_number', v_retailer.fssai_number);
    v_after := v_after || pg_catalog.jsonb_build_object('fssai_number', v_new_fssai_number);
  END IF;
  IF v_new_shop_address IS DISTINCT FROM v_retailer.shop_address THEN
    v_changed_fields := pg_catalog.array_append(v_changed_fields, 'shop_address');
    v_before := v_before || pg_catalog.jsonb_build_object('shop_address', v_retailer.shop_address);
    v_after := v_after || pg_catalog.jsonb_build_object('shop_address', v_new_shop_address);
  END IF;
  IF v_new_city IS DISTINCT FROM v_retailer.city THEN
    v_changed_fields := pg_catalog.array_append(v_changed_fields, 'city');
    v_before := v_before || pg_catalog.jsonb_build_object('city', v_retailer.city);
    v_after := v_after || pg_catalog.jsonb_build_object('city', v_new_city);
  END IF;
  IF v_new_district IS DISTINCT FROM v_retailer.district THEN
    v_changed_fields := pg_catalog.array_append(v_changed_fields, 'district');
    v_before := v_before || pg_catalog.jsonb_build_object('district', v_retailer.district);
    v_after := v_after || pg_catalog.jsonb_build_object('district', v_new_district);
  END IF;
  IF v_new_state IS DISTINCT FROM v_retailer.state THEN
    v_changed_fields := pg_catalog.array_append(v_changed_fields, 'state');
    v_before := v_before || pg_catalog.jsonb_build_object('state', v_retailer.state);
    v_after := v_after || pg_catalog.jsonb_build_object('state', v_new_state);
  END IF;
  IF v_new_pincode IS DISTINCT FROM v_retailer.pincode THEN
    v_changed_fields := pg_catalog.array_append(v_changed_fields, 'pincode');
    v_before := v_before || pg_catalog.jsonb_build_object('pincode', v_retailer.pincode);
    v_after := v_after || pg_catalog.jsonb_build_object('pincode', v_new_pincode);
  END IF;
  IF v_new_area IS DISTINCT FROM v_retailer.area THEN
    v_changed_fields := pg_catalog.array_append(v_changed_fields, 'area');
    v_before := v_before || pg_catalog.jsonb_build_object('area', v_retailer.area);
    v_after := v_after || pg_catalog.jsonb_build_object('area', v_new_area);
  END IF;
  IF v_new_delivery_address IS DISTINCT FROM v_retailer.delivery_address THEN
    v_changed_fields := pg_catalog.array_append(v_changed_fields, 'delivery_address');
    v_before := v_before || pg_catalog.jsonb_build_object('delivery_address', v_retailer.delivery_address);
    v_after := v_after || pg_catalog.jsonb_build_object('delivery_address', v_new_delivery_address);
  END IF;
  IF v_new_booth_number IS DISTINCT FROM v_retailer.booth_number THEN
    v_changed_fields := pg_catalog.array_append(v_changed_fields, 'booth_number');
    v_before := v_before || pg_catalog.jsonb_build_object('booth_number', v_retailer.booth_number);
    v_after := v_after || pg_catalog.jsonb_build_object('booth_number', v_new_booth_number);
  END IF;
  IF v_new_delivery_slot IS DISTINCT FROM v_retailer.delivery_slot THEN
    v_changed_fields := pg_catalog.array_append(v_changed_fields, 'delivery_slot');
    v_before := v_before || pg_catalog.jsonb_build_object('delivery_slot', v_retailer.delivery_slot);
    v_after := v_after || pg_catalog.jsonb_build_object('delivery_slot', v_new_delivery_slot);
  END IF;
  IF v_new_daily_milk_demand IS DISTINCT FROM v_retailer.daily_milk_demand_liters THEN
    v_changed_fields := pg_catalog.array_append(v_changed_fields, 'daily_milk_demand_liters');
    v_before := v_before || pg_catalog.jsonb_build_object('daily_milk_demand_liters', v_retailer.daily_milk_demand_liters);
    v_after := v_after || pg_catalog.jsonb_build_object('daily_milk_demand_liters', v_new_daily_milk_demand);
  END IF;

  -- Skip DB mutation, audit_logs, and timeline when no permitted field changed
  IF pg_catalog.cardinality(v_changed_fields) = 0 THEN
    RETURN pg_catalog.jsonb_build_object(
      'success', TRUE,
      'changed', FALSE,
      'retailer_id', v_retailer.id,
      'account_code', v_retailer.account_code,
      'changed_fields', '[]'::JSONB
    );
  END IF;

  -- 5. Perform permitted profile update
  UPDATE public.retailers
  SET business_name = v_new_business_name,
      owner_name = v_new_owner_name,
      phone = v_new_phone,
      email = v_new_email,
      business_type = v_new_business_type,
      fssai_number = v_new_fssai_number,
      shop_address = v_new_shop_address,
      city = v_new_city,
      district = v_new_district,
      state = v_new_state,
      pincode = v_new_pincode,
      area = v_new_area,
      delivery_address = v_new_delivery_address,
      booth_number = v_new_booth_number,
      delivery_slot = v_new_delivery_slot,
      daily_milk_demand_liters = v_new_daily_milk_demand
  WHERE id = p_retailer_id;

  -- 6. Resolve authenticated actor identity for audit + timeline
  SELECT p.full_name INTO v_actor_name
  FROM public.profiles p
  WHERE p.id = auth.uid();

  SELECT ur.role::TEXT INTO v_actor_role
  FROM public.user_roles ur
  WHERE ur.user_id = auth.uid()
    AND ur.is_active = TRUE;

  v_actor_name := COALESCE(v_actor_name, 'Admin Staff');
  v_actor_role := COALESCE(v_actor_role, 'ADMIN');

  -- 7. Write tamper-evident audit entry & timeline event in the same transaction
  PERFORM public.write_audit_log(
    auth.uid(),
    v_actor_name,
    v_actor_role,
    'RETAILER_PROFILE_UPDATED',
    'Retailer Profile Updated',
    'RETAILER',
    v_retailer.account_code,
    v_before,
    v_after,
    'Updated fields: ' || pg_catalog.array_to_string(v_changed_fields, ', ')
  );

  INSERT INTO public.retailer_timeline_events (
    retailer_id,
    title,
    description,
    actor_id,
    actor_name,
    actor_role,
    category
  ) VALUES (
    p_retailer_id,
    'Retailer Profile Updated',
    'Updated profile fields: ' || pg_catalog.array_to_string(v_changed_fields, ', ') || '.',
    auth.uid(),
    v_actor_name,
    v_actor_role,
    'VERIFICATION'
  );

  RETURN pg_catalog.jsonb_build_object(
    'success', TRUE,
    'changed', TRUE,
    'retailer_id', v_retailer.id,
    'account_code', v_retailer.account_code,
    'changed_fields', pg_catalog.to_jsonb(v_changed_fields)
  );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_update_retailer_profile(
  UUID, TEXT, TEXT, TEXT, TEXT, BOOLEAN, TEXT, TEXT, BOOLEAN, TEXT, TEXT, TEXT, BOOLEAN, TEXT, TEXT, TEXT, TEXT, TEXT, BOOLEAN, TEXT, NUMERIC
) FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.admin_update_retailer_profile(
  UUID, TEXT, TEXT, TEXT, TEXT, BOOLEAN, TEXT, TEXT, BOOLEAN, TEXT, TEXT, TEXT, BOOLEAN, TEXT, TEXT, TEXT, TEXT, TEXT, BOOLEAN, TEXT, NUMERIC
) TO authenticated;
