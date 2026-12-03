import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging";
const ANDROID_CHANNEL_ID = "yog_milk_notifications";

// Short-lived in-memory deduplication cache per worker instance
const recentDispatches = new Map<string, number>();

function isDuplicateDispatch(notificationId: string): boolean {
  const now = Date.now();
  for (const [key, ts] of recentDispatches.entries()) {
    if (now - ts > 60_000) recentDispatches.delete(key);
  }
  if (recentDispatches.has(notificationId)) return true;
  recentDispatches.set(notificationId, now);
  return false;
}

function constantTimeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

function base64UrlEncode(data: Uint8Array | string): string {
  const bytes =
    typeof data === "string" ? new TextEncoder().encode(data) : data;
  let binary = "";
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const normalized = pem
    .replace(/\\n/g, "\n")
    .replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "")
    .replace(/\s+/g, "");
  const binary = atob(normalized);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes.buffer;
}

async function getFcmAccessToken(
  clientEmail: string,
  privateKeyPem: string
): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64UrlEncode(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claim = base64UrlEncode(
    JSON.stringify({
      iss: clientEmail,
      scope: FCM_SCOPE,
      aud: "https://oauth2.googleapis.com/token",
      exp: now + 3600,
      iat: now,
    })
  );
  const signingInput = `${header}.${claim}`;

  const cryptoKey = await crypto.subtle.importKey(
    "pkcs8",
    pemToArrayBuffer(privateKeyPem),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"]
  );

  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    cryptoKey,
    new TextEncoder().encode(signingInput)
  );

  const jwt = `${signingInput}.${base64UrlEncode(new Uint8Array(signature))}`;

  const tokenRes = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });

  if (!tokenRes.ok) {
    throw new Error(`OAuth token exchange failed with status ${tokenRes.status}`);
  }

  const tokenJson = (await tokenRes.json()) as { access_token?: string };
  if (!tokenJson.access_token) {
    throw new Error("OAuth response missing access_token");
  }
  return tokenJson.access_token;
}

function isInvalidFcmTokenError(status: number, bodyText: string): boolean {
  if (status === 404) return true;
  return (
    bodyText.includes("UNREGISTERED") ||
    bodyText.includes("Requested entity was not found") ||
    bodyText.includes("registration token is not a valid FCM registration token")
  );
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { "Content-Type": "application/json" },
    });
  }

  const expectedSecret = Deno.env.get("NOTIFICATION_WEBHOOK_SECRET") ?? "";
  const providedSecret = req.headers.get("x-webhook-secret") ?? "";

  if (!expectedSecret || !constantTimeEqual(providedSecret, expectedSecret)) {
    return new Response(JSON.stringify({ error: "Unauthorized" }), {
      status: 401,
      headers: { "Content-Type": "application/json" },
    });
  }

  let payload: Record<string, unknown>;
  try {
    payload = (await req.json()) as Record<string, unknown>;
  } catch {
    return new Response(JSON.stringify({ error: "Invalid JSON payload" }), {
      status: 400,
      headers: { "Content-Type": "application/json" },
    });
  }

  const record = payload.record as Record<string, unknown> | undefined;
  const notificationId =
    (typeof payload.notification_id === "string" && payload.notification_id) ||
    (typeof record?.id === "string" && record.id) ||
    "";

  if (!notificationId) {
    return new Response(
      JSON.stringify({ error: "notification_id is required" }),
      { status: 400, headers: { "Content-Type": "application/json" } }
    );
  }

  if (isDuplicateDispatch(notificationId)) {
    return new Response(
      JSON.stringify({ success: true, deduplicated: true, notification_id: notificationId }),
      { status: 200, headers: { "Content-Type": "application/json" } }
    );
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const fcmProjectId = Deno.env.get("FCM_PROJECT_ID") ?? "";
  const fcmClientEmail = Deno.env.get("FCM_CLIENT_EMAIL") ?? "";
  const fcmPrivateKey = Deno.env.get("FCM_PRIVATE_KEY") ?? "";

  if (!supabaseUrl || !serviceRoleKey) {
    return new Response(
      JSON.stringify({ error: "Supabase service environment not configured" }),
      { status: 500, headers: { "Content-Type": "application/json" } }
    );
  }

  if (!fcmProjectId || !fcmClientEmail || !fcmPrivateKey) {
    return new Response(
      JSON.stringify({
        error: "FCM credentials are not configured",
        notification_id: notificationId,
      }),
      { status: 503, headers: { "Content-Type": "application/json" } }
    );
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false },
  });

  // 1. Fetch authoritative notification record
  const { data: notif, error: notifErr } = await supabase
    .from("notifications")
    .select(
      "id, recipient_user_id, recipient_role, category, priority, event_type, title_en, body_en, reference_id, action_route"
    )
    .eq("id", notificationId)
    .maybeSingle();

  if (notifErr || !notif) {
    return new Response(
      JSON.stringify({ error: "Notification record not found" }),
      { status: 404, headers: { "Content-Type": "application/json" } }
    );
  }

  // 2. Resolve target device tokens
  let targetUserIds: string[] = [];
  if (notif.recipient_user_id) {
    targetUserIds = [notif.recipient_user_id as string];
  } else if (notif.recipient_role === "RETAILER") {
    const { data: retailers } = await supabase
      .from("retailers")
      .select("user_id")
      .eq("approval_status", "APPROVED");
    targetUserIds = (retailers ?? []).map((r) => r.user_id as string);
  } else if (notif.recipient_role === "ADMIN") {
    const { data: staff } = await supabase
      .from("user_roles")
      .select("user_id")
      .eq("is_active", true);
    targetUserIds = (staff ?? []).map((s) => s.user_id as string);
  }

  if (targetUserIds.length === 0) {
    return new Response(
      JSON.stringify({
        success: true,
        notification_id: notificationId,
        sent: 0,
        deactivated: 0,
      }),
      { status: 200, headers: { "Content-Type": "application/json" } }
    );
  }

  const { data: tokens, error: tokErr } = await supabase
    .from("device_tokens")
    .select("id, fcm_token")
    .in("user_id", targetUserIds)
    .eq("is_active", true)
    .eq("platform", "ANDROID");

  if (tokErr) {
    return new Response(
      JSON.stringify({ error: "Failed to query device tokens" }),
      { status: 500, headers: { "Content-Type": "application/json" } }
    );
  }

  const activeTokens = tokens ?? [];
  if (activeTokens.length === 0) {
    return new Response(
      JSON.stringify({
        success: true,
        notification_id: notificationId,
        sent: 0,
        deactivated: 0,
      }),
      { status: 200, headers: { "Content-Type": "application/json" } }
    );
  }

  let accessToken: string;
  try {
    accessToken = await getFcmAccessToken(fcmClientEmail, fcmPrivateKey);
  } catch (err) {
    return new Response(
      JSON.stringify({
        error: err instanceof Error ? err.message : "OAuth failed",
      }),
      { status: 502, headers: { "Content-Type": "application/json" } }
    );
  }

  const fcmEndpoint = `https://fcm.googleapis.com/v1/projects/${fcmProjectId}/messages:send`;
  let sentCount = 0;
  let failedCount = 0;
  const invalidTokenIds: string[] = [];

  for (const row of activeTokens) {
    const fcmRes = await fetch(fcmEndpoint, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message: {
          token: row.fcm_token,
          notification: {
            title: notif.title_en,
            body: notif.body_en,
          },
          data: {
            notification_id: String(notif.id),
            category: String(notif.category ?? "SYSTEM"),
            event_type: String(notif.event_type ?? ""),
            reference_id: String(notif.reference_id ?? ""),
            action_route: String(notif.action_route ?? "/notifications"),
          },
          android: {
            priority:
              notif.priority === "URGENT" || notif.priority === "HIGH"
                ? "HIGH"
                : "NORMAL",
            notification: {
              channel_id: ANDROID_CHANNEL_ID,
            },
          },
        },
      }),
    });

    if (fcmRes.ok) {
      sentCount += 1;
    } else {
      failedCount += 1;
      const errBody = await fcmRes.text().catch(() => "");
      if (isInvalidFcmTokenError(fcmRes.status, errBody)) {
        invalidTokenIds.push(row.id as string);
      }
    }
  }

  if (invalidTokenIds.length > 0) {
    await supabase
      .from("device_tokens")
      .update({ is_active: false })
      .in("id", invalidTokenIds);
  }

  return new Response(
    JSON.stringify({
      success: true,
      notification_id: notificationId,
      sent: sentCount,
      failed: failedCount,
      deactivated: invalidTokenIds.length,
    }),
    { status: 200, headers: { "Content-Type": "application/json" } }
  );
});
