-- ============================================================================
-- YOG MILK — Migration 13: Phase 5.2.3 Pending-Block Trigger Sync Fix
-- ============================================================================
-- Forward-only corrective migration resolving P0001 error discovered during
-- cloud runtime testing of place_retailer_order():
--   sync_retailer_pending_payment_block() (trigger on orders) updates
--   retailers.has_pending_payment_block, which was blocked by
--   protect_retailer_privileged_columns() when invoked during a retailer session.
--
-- Fix: Allow ONLY nested trigger depth >= 2 with transaction-local GUC
-- 'yogmilk.internal_pending_block_sync = on' to update has_pending_payment_block
-- while keeping all other privileged columns and direct client updates blocked.
-- ============================================================================

CREATE OR REPLACE FUNCTION public.sync_retailer_pending_payment_block()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_retailer_id UUID;
  v_has_pending BOOLEAN;
BEGIN
  v_retailer_id := COALESCE(NEW.retailer_id, OLD.retailer_id);

  SELECT EXISTS (
    SELECT 1 FROM public.orders
    WHERE retailer_id = v_retailer_id
      AND payment_status IN ('PENDING'::public.payment_status, 'PARTIALLY_PAID'::public.payment_status)
      AND order_status <> 'CANCELLED'::public.order_status
  ) INTO v_has_pending;

  PERFORM pg_catalog.set_config('yogmilk.internal_pending_block_sync', 'on', true);
  UPDATE public.retailers
  SET has_pending_payment_block = v_has_pending
  WHERE id = v_retailer_id;
  PERFORM pg_catalog.set_config('yogmilk.internal_pending_block_sync', 'off', true);

  RETURN COALESCE(NEW, OLD);
END;
$$;

REVOKE ALL ON FUNCTION public.sync_retailer_pending_payment_block() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.protect_retailer_privileged_columns()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF public.is_service_role_context() OR public.is_admin_staff() THEN
    RETURN NEW;
  END IF;

  -- Permit ONLY internal nested trigger (orders -> sync_retailer_pending_payment_block)
  -- to update has_pending_payment_block; direct client UPDATE (pg_trigger_depth() = 1) is blocked.
  IF pg_catalog.pg_trigger_depth() >= 2
     AND pg_catalog.current_setting('yogmilk.internal_pending_block_sync', true) = 'on'
     AND NEW.approval_status IS NOT DISTINCT FROM OLD.approval_status
     AND NEW.account_code IS NOT DISTINCT FROM OLD.account_code
     AND NEW.hold_reason IS NOT DISTINCT FROM OLD.hold_reason
     AND NEW.verified_at IS NOT DISTINCT FROM OLD.verified_at
     AND NEW.verified_by IS NOT DISTINCT FROM OLD.verified_by THEN
    RETURN NEW;
  END IF;

  IF NEW.approval_status IS DISTINCT FROM OLD.approval_status
     OR NEW.has_pending_payment_block IS DISTINCT FROM OLD.has_pending_payment_block
     OR NEW.account_code IS DISTINCT FROM OLD.account_code
     OR NEW.hold_reason IS DISTINCT FROM OLD.hold_reason
     OR NEW.verified_at IS DISTINCT FROM OLD.verified_at
     OR NEW.verified_by IS DISTINCT FROM OLD.verified_by THEN
    RAISE EXCEPTION 'Unauthorized modification of privileged retailer fields.';
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.protect_retailer_privileged_columns() FROM PUBLIC, anon, authenticated;
