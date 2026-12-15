import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const MSG91_FLOW_URL = "https://control.msg91.com/api/v5/flow";
const MAX_WEBHOOK_AGE_SECONDS = 300;
const RATE_WINDOW_SECONDS = 900;
const MAX_OTP_PER_WINDOW = 5;
const MSG91_TIMEOUT_MS = 8000;

function constantTimeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

function decodeBase64(b64: string): Uint8Array {
  const binary = atob(b64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

function encodeBase64(bytes: Uint8Array): string {
  let binary = "";
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary);
}

async function sha256Hex(value: string): Promise<string> {
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(value),
  );
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

async function verifyStandardWebhookSignature(
  rawBody: string,
  webhookId: string,
  webhookTimestamp: string,
  webhookSignature: string,
  secret: string,
): Promise<boolean> {
  if (!webhookId || !webhookTimestamp || !webhookSignature || !secret) {
    return false;
  }

  const tsNum = Number(webhookTimestamp);
  if (!Number.isFinite(tsNum)) return false;
  const nowSec = Math.floor(Date.now() / 1000);
  if (Math.abs(nowSec - tsNum) > MAX_WEBHOOK_AGE_SECONDS) {
    return false;
  }

  // Strip Supabase/Standard Webhooks "v1,whsec_" or "whsec_" prefix
  const normalizedSecret = secret
    .replace(/^v1,/, "")
    .replace(/^whsec_/, "")
    .trim();

  let keyBytes: Uint8Array;
  try {
    keyBytes = decodeBase64(normalizedSecret);
  } catch {
    return false;
  }

  const cryptoKey = await crypto.subtle.importKey(
    "raw",
    keyBytes,
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );

  const signedPayload = `${webhookId}.${webhookTimestamp}.${rawBody}`;
  const sigBuffer = await crypto.subtle.sign(
    "HMAC",
    cryptoKey,
    new TextEncoder().encode(signedPayload),
  );
  const expectedSig = encodeBase64(new Uint8Array(sigBuffer));

  // Header may contain multiple space-delimited signatures: "v1,<b64> v1,<b64>"
  const candidates = webhookSignature.trim().split(/\s+/);
  for (const candidate of candidates) {
    const [version, sig] = candidate.split(",", 2);
    if (version === "v1" && sig && constantTimeEqual(sig, expectedSig)) {
      return true;
    }
  }
  return false;
}

function normalizeMsg91Phone(rawPhone: string): string | null {
  const digits = rawPhone.replace(/\D/g, "");
  if (digits.length === 10 && /^[6-9]\d{9}$/.test(digits)) {
    return `91${digits}`;
  }
  if (digits.length >= 11 && digits.length <= 15) {
    return digits;
  }
  return null;
}

function jsonResponse(body: Record<string, unknown>, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  const hookSecret = Deno.env.get("SEND_SMS_HOOK_SECRET") ?? "";
  if (!hookSecret) {
    console.error(
      JSON.stringify({ event: "send_sms_config_error", reason: "missing_hook_secret" }),
    );
    return jsonResponse({ error: "Send SMS hook secret not configured" }, 500);
  }

  const rawBody = await req.text();
  const webhookId = req.headers.get("webhook-id") ?? "";
  const webhookTimestamp = req.headers.get("webhook-timestamp") ?? "";
  const webhookSignature = req.headers.get("webhook-signature") ?? "";

  const isValidSig = await verifyStandardWebhookSignature(
    rawBody,
    webhookId,
    webhookTimestamp,
    webhookSignature,
    hookSecret,
  );
  if (!isValidSig) {
    console.warn(
      JSON.stringify({ event: "send_sms_unauthorized", webhook_id: webhookId }),
    );
    return jsonResponse({ error: "Invalid webhook signature" }, 401);
  }

  let payload: { user?: { id?: string; phone?: string }; sms?: { otp?: string } };
  try {
    payload = JSON.parse(rawBody);
  } catch {
    return jsonResponse({ error: "Invalid JSON payload" }, 400);
  }

  const userId = payload.user?.id ?? "";
  const rawPhone = payload.user?.phone ?? "";
  const otp = (payload.sms?.otp ?? "").trim();

  const msg91Phone = normalizeMsg91Phone(rawPhone);
  if (!msg91Phone || !/^\d{4,8}$/.test(otp)) {
    return jsonResponse({ error: "Invalid phone number or OTP payload" }, 400);
  }

  const phoneLast4 = msg91Phone.slice(-4);
  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (!supabaseUrl || !serviceRoleKey) {
    console.error(
      JSON.stringify({ event: "send_sms_config_error", reason: "missing_supabase_service_env" }),
    );
    return jsonResponse({ error: "Supabase service environment not configured" }, 500);
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false },
  });

  // 1. Enforce suspended/blocked account check if retailer row already exists
  if (userId) {
    const { data: retailer } = await supabase
      .from("retailers")
      .select("approval_status")
      .eq("user_id", userId)
      .maybeSingle();

    if (retailer?.approval_status === "SUSPENDED") {
      console.warn(
        JSON.stringify({
          event: "send_sms_blocked_suspended",
          user_id: userId,
          phone_last4: phoneLast4,
        }),
      );
      return jsonResponse({ error: "Retailer account is suspended." }, 403);
    }
  }

  // 2. Persistent, atomic webhook deduplication + per-phone rate limiting
  const phoneHash = await sha256Hex(msg91Phone);
  const { data: guardData, error: guardErr } = await supabase.rpc(
    "check_and_record_sms_hook_dispatch",
    {
      p_webhook_id: webhookId,
      p_phone_hash: phoneHash,
      p_window_seconds: RATE_WINDOW_SECONDS,
      p_max_requests: MAX_OTP_PER_WINDOW,
    },
  );

  if (guardErr) {
    console.error(
      JSON.stringify({
        event: "send_sms_guard_error",
        user_id: userId,
        phone_last4: phoneLast4,
      }),
    );
    return jsonResponse({ error: "Rate-limit guard unavailable" }, 500);
  }

  const guard = (guardData ?? {}) as { allowed?: boolean; reason?: string };
  if (guard.allowed === false) {
    if (guard.reason === "duplicate_webhook") {
      console.info(
        JSON.stringify({ event: "send_sms_deduplicated", webhook_id: webhookId }),
      );
      return jsonResponse({}, 200);
    }
    console.warn(
      JSON.stringify({
        event: "send_sms_rate_limited",
        user_id: userId,
        phone_last4: phoneLast4,
      }),
    );
    return jsonResponse(
      { error: "Too many OTP requests. Please wait before retrying." },
      429,
    );
  }

  // 3. Verify MSG91 credentials before calling provider
  const msg91AuthKey = Deno.env.get("MSG91_AUTH_KEY") ?? "";
  const msg91TemplateId = Deno.env.get("MSG91_OTP_TEMPLATE_ID") ?? "";
  const msg91VarName = (Deno.env.get("MSG91_OTP_VAR_NAME") ?? "OTP").trim() || "OTP";
  const msg91SenderId = (Deno.env.get("MSG91_SENDER_ID") ?? "").trim();

  if (!msg91AuthKey || !msg91TemplateId) {
    console.error(
      JSON.stringify({ event: "send_sms_config_error", reason: "missing_msg91_secrets" }),
    );
    return jsonResponse({ error: "MSG91 credentials are not configured" }, 503);
  }

  const flowBody: Record<string, unknown> = {
    template_id: msg91TemplateId,
    short_url: "0",
    recipients: [
      {
        mobiles: msg91Phone,
        [msg91VarName]: otp,
      },
    ],
  };
  if (msg91SenderId) {
    flowBody.sender = msg91SenderId;
  }

  try {
    const res = await fetch(MSG91_FLOW_URL, {
      method: "POST",
      headers: {
        authkey: msg91AuthKey,
        "Content-Type": "application/json",
        Accept: "application/json",
      },
      body: JSON.stringify(flowBody),
      signal: AbortSignal.timeout(MSG91_TIMEOUT_MS),
    });

    const responseText = await res.text();
    let parsed: { type?: string; message?: string } = {};
    try {
      parsed = JSON.parse(responseText);
    } catch {
      // Non-JSON response
    }

    if (!res.ok || parsed.type === "error") {
      console.error(
        JSON.stringify({
          event: "send_sms_provider_error",
          user_id: userId,
          phone_last4: phoneLast4,
          http_status: res.status,
          provider_type: parsed.type ?? "unknown",
        }),
      );
      return jsonResponse({ error: "Failed to dispatch OTP SMS via MSG91" }, 502);
    }

    console.info(
      JSON.stringify({
        event: "send_sms_dispatched",
        webhook_id: webhookId,
        user_id: userId,
        phone_last4: phoneLast4,
        provider_type: parsed.type ?? "success",
      }),
    );

    return jsonResponse({}, 200);
  } catch (err) {
    const isTimeout =
      err instanceof Error &&
      (err.name === "TimeoutError" || err.name === "AbortError");
    console.error(
      JSON.stringify({
        event: isTimeout ? "send_sms_provider_timeout" : "send_sms_network_error",
        user_id: userId,
        phone_last4: phoneLast4,
      }),
    );
    return jsonResponse(
      { error: isTimeout ? "MSG91 request timed out" : "MSG91 network error" },
      isTimeout ? 504 : 502,
    );
  }
});
