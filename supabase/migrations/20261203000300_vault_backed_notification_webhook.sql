-- P2-04: Vault-Backed Notification Webhook Secret Hardening
-- Replaces the native supabase_functions.http_request trigger (which stores plaintext
-- x-webhook-secret in pg_trigger) with a SECURITY DEFINER trigger function that reads
-- the secret at runtime from vault.decrypted_secrets ('notification_webhook_secret').
--
-- Pre-requisite before/with applying:
--   Store the rotated secret in Supabase Vault and Edge Function secrets:
--     SELECT vault.create_secret('<rotated_secret>', 'notification_webhook_secret', '...');
--     npx supabase secrets set NOTIFICATION_WEBHOOK_SECRET=<rotated_secret>

BEGIN;

DROP TRIGGER IF EXISTS send_push_on_notification_insert ON public.notifications;

CREATE OR REPLACE FUNCTION public.dispatch_notification_push_webhook()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_secret TEXT;
  v_payload JSONB;
BEGIN
  SELECT decrypted_secret INTO v_secret
  FROM vault.decrypted_secrets
  WHERE name = 'notification_webhook_secret'
  ORDER BY created_at DESC
  LIMIT 1;

  IF v_secret IS NULL OR v_secret = '' THEN
    RAISE WARNING 'notification_webhook_secret missing in vault.decrypted_secrets; skipping push webhook for notification %', NEW.id;
    RETURN NEW;
  END IF;

  v_payload := pg_catalog.jsonb_build_object(
    'type', 'INSERT',
    'table', 'notifications',
    'schema', 'public',
    'record', pg_catalog.to_jsonb(NEW)
  );

  PERFORM net.http_post(
    url := 'https://vnojbpbldezaxiszzgpc.supabase.co/functions/v1/send-push-notification',
    headers := pg_catalog.jsonb_build_object(
      'Content-Type', 'application/json',
      'x-webhook-secret', v_secret
    ),
    body := v_payload,
    timeout_milliseconds := 5000
  );

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.dispatch_notification_push_webhook() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER send_push_on_notification_insert
  AFTER INSERT ON public.notifications
  FOR EACH ROW
  EXECUTE FUNCTION public.dispatch_notification_push_webhook();

COMMIT;
