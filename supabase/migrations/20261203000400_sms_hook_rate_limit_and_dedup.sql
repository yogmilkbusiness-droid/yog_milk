-- P2-01: Persistent, Atomic Webhook Deduplication & Per-Phone OTP Rate Limiting
-- Replaces in-memory Edge Function Maps with PostgreSQL-backed concurrency-safe state.
-- Strictly restricted to service_role (no anon or authenticated access).

BEGIN;

CREATE TABLE IF NOT EXISTS public.sms_hook_dedup (
  webhook_id TEXT PRIMARY KEY,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.sms_otp_rate_limits (
  phone_hash TEXT NOT NULL,
  window_start TIMESTAMPTZ NOT NULL,
  request_count INTEGER NOT NULL DEFAULT 1,
  PRIMARY KEY (phone_hash, window_start)
);

ALTER TABLE public.sms_hook_dedup ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sms_otp_rate_limits ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.sms_hook_dedup FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.sms_otp_rate_limits FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.check_and_record_sms_hook_dispatch(
  p_webhook_id TEXT,
  p_phone_hash TEXT,
  p_window_seconds INTEGER DEFAULT 900,
  p_max_requests INTEGER DEFAULT 5
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_now TIMESTAMPTZ := pg_catalog.clock_timestamp();
  v_bucket TIMESTAMPTZ;
  v_inserted_id TEXT;
  v_count INTEGER;
BEGIN
  IF p_phone_hash IS NULL OR p_phone_hash = '' THEN
    RAISE EXCEPTION 'phone_hash is required.' USING ERRCODE = '22023';
  END IF;

  -- Prune expired entries older than 24 hours
  DELETE FROM public.sms_hook_dedup
  WHERE created_at < v_now - INTERVAL '24 hours';

  DELETE FROM public.sms_otp_rate_limits
  WHERE window_start < v_now - INTERVAL '24 hours';

  -- 1. Persistent webhook-id deduplication
  IF p_webhook_id IS NOT NULL AND p_webhook_id <> '' THEN
    INSERT INTO public.sms_hook_dedup (webhook_id, created_at)
    VALUES (p_webhook_id, v_now)
    ON CONFLICT (webhook_id) DO NOTHING
    RETURNING webhook_id INTO v_inserted_id;

    IF v_inserted_id IS NULL THEN
      RETURN pg_catalog.jsonb_build_object(
        'allowed', FALSE,
        'reason', 'duplicate_webhook'
      );
    END IF;
  END IF;

  -- 2. Atomic per-phone sliding-bucket rate limit
  v_bucket := pg_catalog.to_timestamp(
    pg_catalog.floor(EXTRACT(EPOCH FROM v_now) / p_window_seconds) * p_window_seconds
  );

  INSERT INTO public.sms_otp_rate_limits (phone_hash, window_start, request_count)
  VALUES (p_phone_hash, v_bucket, 1)
  ON CONFLICT (phone_hash, window_start)
  DO UPDATE SET request_count = public.sms_otp_rate_limits.request_count + 1
  RETURNING request_count INTO v_count;

  IF v_count > p_max_requests THEN
    RETURN pg_catalog.jsonb_build_object(
      'allowed', FALSE,
      'reason', 'rate_limited',
      'count', v_count
    );
  END IF;

  RETURN pg_catalog.jsonb_build_object(
    'allowed', TRUE,
    'count', v_count
  );
END;
$$;

REVOKE ALL ON FUNCTION public.check_and_record_sms_hook_dispatch(TEXT, TEXT, INTEGER, INTEGER)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.check_and_record_sms_hook_dispatch(TEXT, TEXT, INTEGER, INTEGER)
  TO service_role;

COMMIT;
