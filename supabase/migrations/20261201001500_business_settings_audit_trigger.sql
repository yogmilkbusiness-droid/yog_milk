-- ============================================================================
-- YOG MILK — Phase 6.1: Database-Controlled Audit Trigger for business_settings
-- Migration: 20261201001500_business_settings_audit_trigger.sql
--
-- Purpose:
--   1. Enforce server-side actor attribution on `public.business_settings`:
--        - Authenticated user: `NEW.updated_by := auth.uid()` (browser cannot spoof).
--        - Trusted service_role: `NEW.updated_by` cleared to NULL unless explicitly
--          set to a different active admin user ID (never inherits OLD.updated_by).
--        - DB maintenance (auth.uid() IS NULL, non-service_role): `NEW.updated_by := NULL`.
--   2. Automatically invoke internal SECURITY DEFINER `public.write_audit_log`
--      on meaningful UPDATEs to `public.business_settings`, capturing previous and
--      new JSONB values without duplicating records on no-op updates.
--
-- NOTE: Applied and verified on yog-milk-development (vnojbpbldezaxiszzgpc) on 2026-12-01.
-- ============================================================================

CREATE OR REPLACE FUNCTION public.set_business_settings_updated_by()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_valid_admin BOOLEAN := FALSE;
BEGIN
  IF auth.uid() IS NOT NULL THEN
    -- Case A: Authenticated request — always derive actor from verified JWT
    NEW.updated_by := auth.uid();
  ELSIF public.is_service_role_context() THEN
    -- Case B: Trusted service_role — only accept an explicitly supplied NEW.updated_by
    -- that differs from OLD.updated_by AND belongs to an active admin in user_roles.
    IF NEW.updated_by IS NOT NULL AND NEW.updated_by IS DISTINCT FROM OLD.updated_by THEN
      SELECT EXISTS (
        SELECT 1 FROM public.user_roles ur
        WHERE ur.user_id = NEW.updated_by
          AND ur.is_active = TRUE
      ) INTO v_valid_admin;

      IF NOT v_valid_admin THEN
        NEW.updated_by := NULL;
      END IF;
    ELSE
      NEW.updated_by := NULL;
    END IF;
  ELSE
    -- Case C: Direct SQL / DB maintenance without auth context — never inherit OLD.updated_by
    NEW.updated_by := NULL;
  END IF;

  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.audit_business_settings_update()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_actor_id UUID;
  v_actor_name TEXT;
  v_actor_role TEXT;
BEGIN
  -- Skip audit entry for no-op updates where only metadata (updated_at / updated_by) changed
  IF (pg_catalog.to_jsonb(OLD) - 'updated_at' - 'updated_by')
     IS NOT DISTINCT FROM
     (pg_catalog.to_jsonb(NEW) - 'updated_at' - 'updated_by') THEN
    RETURN NEW;
  END IF;

  IF auth.uid() IS NOT NULL THEN
    v_actor_id := auth.uid();

    SELECT p.full_name INTO v_actor_name
    FROM public.profiles p
    WHERE p.id = v_actor_id;

    -- user_roles.user_id is UNIQUE; require is_active = TRUE so inactive roles are not attributed
    SELECT ur.role::TEXT INTO v_actor_role
    FROM public.user_roles ur
    WHERE ur.user_id = v_actor_id
      AND ur.is_active = TRUE;

    v_actor_name := COALESCE(v_actor_name, 'Authenticated User');
    v_actor_role := COALESCE(v_actor_role, 'AUTHENTICATED_USER');
  ELSIF public.is_service_role_context() THEN
    v_actor_id := NEW.updated_by;

    IF v_actor_id IS NOT NULL THEN
      SELECT p.full_name INTO v_actor_name
      FROM public.profiles p
      WHERE p.id = v_actor_id;

      SELECT ur.role::TEXT INTO v_actor_role
      FROM public.user_roles ur
      WHERE ur.user_id = v_actor_id
        AND ur.is_active = TRUE;
    END IF;

    v_actor_name := COALESCE(v_actor_name, 'Supabase Service Role');
    v_actor_role := COALESCE(v_actor_role, 'SERVICE_ROLE');
  ELSE
    v_actor_id := NULL;
    v_actor_name := 'Database Maintenance';
    v_actor_role := 'SYSTEM';
  END IF;

  PERFORM public.write_audit_log(
    v_actor_id,
    v_actor_name,
    v_actor_role,
    'SETTINGS_UPDATED',
    'Updated Business Settings',
    'SETTINGS',
    'business_settings#1',
    pg_catalog.to_jsonb(OLD),
    pg_catalog.to_jsonb(NEW),
    'Business settings updated via database trigger.'
  );

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.set_business_settings_updated_by() FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.audit_business_settings_update() FROM PUBLIC, anon, authenticated, service_role;

DROP TRIGGER IF EXISTS trg_business_settings_set_updated_by ON public.business_settings;
CREATE TRIGGER trg_business_settings_set_updated_by
  BEFORE UPDATE ON public.business_settings
  FOR EACH ROW
  EXECUTE FUNCTION public.set_business_settings_updated_by();

DROP TRIGGER IF EXISTS trg_business_settings_audit ON public.business_settings;
CREATE TRIGGER trg_business_settings_audit
  AFTER UPDATE ON public.business_settings
  FOR EACH ROW
  EXECUTE FUNCTION public.audit_business_settings_update();
