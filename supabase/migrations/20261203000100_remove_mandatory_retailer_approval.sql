-- YM-016 Follow-up: Remove mandatory manual retailer verification/approval
-- Newly registered retailers become immediately active ('APPROVED' canonical status).
-- Admin suspension/blocking/deactivation controls remain strictly enforced.
-- fssai_number is already nullable text with no NOT NULL constraint.

BEGIN;

-- 1. Set default approval_status for new retailers to 'APPROVED'
ALTER TABLE public.retailers
  ALTER COLUMN approval_status SET DEFAULT 'APPROVED'::public.retailer_status;

-- 2. Activate any existing retailers stuck in WAITING_APPROVAL
UPDATE public.retailers
SET approval_status = 'APPROVED'::public.retailer_status,
    verified_at = COALESCE(verified_at, pg_catalog.now())
WHERE approval_status = 'WAITING_APPROVAL'::public.retailer_status;

-- 3. Update self-signup RLS policy to allow immediate 'APPROVED' status on INSERT
--    (Retailers still cannot set has_pending_payment_block = true or update approval_status later.)
DROP POLICY IF EXISTS retailers_insert_own_signup ON public.retailers;
CREATE POLICY retailers_insert_own_signup ON public.retailers
  FOR INSERT TO authenticated
  WITH CHECK (
    (user_id = auth.uid())
    AND (approval_status = 'APPROVED'::public.retailer_status)
    AND (has_pending_payment_block = false)
  );

COMMIT;
