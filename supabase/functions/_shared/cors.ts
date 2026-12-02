const DEFAULT_DEV_ORIGINS = [
  "http://localhost:3000",
  "http://127.0.0.1:3000",
];

function getAllowedOrigins(): string[] {
  const configured = Deno.env.get("ALLOWED_ORIGINS") ?? "";
  const extra = configured
    .split(",")
    .map((origin) => origin.trim())
    .filter((origin) => origin.length > 0);
  return Array.from(new Set([...DEFAULT_DEV_ORIGINS, ...extra]));
}

export function isOriginAllowed(origin: string | null): boolean {
  if (!origin) return false;
  return getAllowedOrigins().includes(origin);
}

export function buildCorsHeaders(req: Request): Record<string, string> {
  const origin = req.headers.get("origin");
  const headers: Record<string, string> = {
    "Vary": "Origin",
    "Access-Control-Allow-Headers":
      "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  };

  if (origin && isOriginAllowed(origin)) {
    headers["Access-Control-Allow-Origin"] = origin;
  }

  return headers;
}

export function handleCorsPreflight(req: Request): Response | null {
  if (req.method !== "OPTIONS") {
    return null;
  }

  const origin = req.headers.get("origin");
  if (origin && !isOriginAllowed(origin)) {
    return new Response(
      JSON.stringify({
        ok: false,
        error: { code: "FORBIDDEN_ORIGIN", message: "Origin not allowed." },
      }),
      {
        status: 403,
        headers: { "Content-Type": "application/json", "Vary": "Origin" },
      },
    );
  }

  return new Response(null, {
    status: 204,
    headers: buildCorsHeaders(req),
  });
}
