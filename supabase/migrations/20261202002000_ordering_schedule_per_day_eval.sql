-- ============================================================================
-- YOG MILK — YM-010: Per-Day Ordering Schedule Evaluation
-- Migration: 20261202002000_ordering_schedule_per_day_eval.sql
--
-- Purpose:
--   1. Extend `public.is_ordering_window_open(p_check_at)` so that when
--      `ordering_schedules.weekly_days` contains an entry for the current
--      ISO weekday (`MON`..`SUN`), per-day `enabled`, `openTime`, and
--      `closeTime` are enforced; otherwise falls back to `operating_days`,
--      `open_time`, and `close_time`.
--   2. Grant EXECUTE on `is_ordering_window_open(TIMESTAMPTZ)` to `authenticated`
--      so both Admin and Flutter (`YM-020`) can query the same server-side
--      gate evaluation used by `place_retailer_order()`.
-- ============================================================================

CREATE OR REPLACE FUNCTION public.is_ordering_window_open(
  p_check_at TIMESTAMPTZ DEFAULT pg_catalog.now()
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_schedule public.ordering_schedules%ROWTYPE;
  v_ist_ts TIMESTAMP;
  v_ist_date DATE;
  v_ist_time TIME;
  v_iso_dow INTEGER;
  v_day_code TEXT;
  v_exc public.ordering_schedule_exceptions%ROWTYPE;
  v_day_entry JSONB;
  v_day_enabled BOOLEAN;
  v_open_time TIME;
  v_close_time TIME;
BEGIN
  SELECT * INTO v_schedule FROM public.ordering_schedules LIMIT 1;

  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object(
      'is_open', FALSE,
      'reason', 'Ordering schedule not configured.',
      'is_exception', FALSE
    );
  END IF;

  v_ist_ts := p_check_at AT TIME ZONE v_schedule.timezone;
  v_ist_date := v_ist_ts::DATE;
  v_ist_time := v_ist_ts::TIME;
  v_iso_dow := EXTRACT(ISODOW FROM v_ist_ts)::INTEGER;
  v_day_code := CASE v_iso_dow
    WHEN 1 THEN 'MON'
    WHEN 2 THEN 'TUE'
    WHEN 3 THEN 'WED'
    WHEN 4 THEN 'THU'
    WHEN 5 THEN 'FRI'
    WHEN 6 THEN 'SAT'
    ELSE 'SUN'
  END;

  -- 1. Special calendar exception closures override weekly schedule
  SELECT * INTO v_exc
  FROM public.ordering_schedule_exceptions
  WHERE exception_date = v_ist_date
  LIMIT 1;

  IF FOUND THEN
    RETURN pg_catalog.jsonb_build_object(
      'is_open', FALSE,
      'reason', v_exc.reason,
      'is_exception', TRUE,
      'exception_name', v_exc.name
    );
  END IF;

  -- 2. Check per-day entry inside weekly_days JSONB if populated
  IF pg_catalog.jsonb_typeof(v_schedule.weekly_days) = 'array'
     AND pg_catalog.jsonb_array_length(v_schedule.weekly_days) > 0 THEN
    SELECT elem INTO v_day_entry
    FROM pg_catalog.jsonb_array_elements(v_schedule.weekly_days) AS elem
    WHERE UPPER(COALESCE(elem->>'dayCode', '')) = v_day_code
    LIMIT 1;
  END IF;

  IF v_day_entry IS NOT NULL THEN
    v_day_enabled := COALESCE((v_day_entry->>'enabled')::BOOLEAN, FALSE);
    IF NOT v_day_enabled THEN
      RETURN pg_catalog.jsonb_build_object(
        'is_open', FALSE,
        'reason', 'The ordering window is closed today. We''ll notify you when ordering opens again.',
        'is_exception', FALSE
      );
    END IF;

    v_open_time := COALESCE(NULLIF(v_day_entry->>'openTime', '')::TIME, v_schedule.open_time);
    v_close_time := COALESCE(NULLIF(v_day_entry->>'closeTime', '')::TIME, v_schedule.close_time);
  ELSE
    -- Fallback to operating_days + open_time/close_time
    IF NOT (v_iso_dow = ANY(v_schedule.operating_days)) THEN
      RETURN pg_catalog.jsonb_build_object(
        'is_open', FALSE,
        'reason', 'The ordering window is closed today. We''ll notify you when ordering opens again.',
        'is_exception', FALSE
      );
    END IF;
    v_open_time := v_schedule.open_time;
    v_close_time := v_schedule.close_time;
  END IF;

  IF v_ist_time < v_open_time OR v_ist_time >= v_close_time THEN
    RETURN pg_catalog.jsonb_build_object(
      'is_open', FALSE,
      'reason', 'The ordering window is closed. We''ll notify you when ordering opens again.',
      'is_exception', FALSE,
      'opens_at', v_open_time::TEXT,
      'closes_at', v_close_time::TEXT
    );
  END IF;

  RETURN pg_catalog.jsonb_build_object(
    'is_open', TRUE,
    'reason', NULL,
    'is_exception', FALSE,
    'opens_at', v_open_time::TEXT,
    'closes_at', v_close_time::TEXT
  );
END;
$$;

REVOKE ALL ON FUNCTION public.is_ordering_window_open(TIMESTAMPTZ) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_ordering_window_open(TIMESTAMPTZ) TO authenticated;
