import { buildCorsHeaders } from "./cors.ts";

export interface ApiErrorPayload {
  code: string;
  message: string;
}

export function jsonSuccess<T>(
  req: Request,
  data: T,
  status = 200,
): Response {
  return new Response(JSON.stringify({ ok: true, data }), {
    status,
    headers: {
      ...buildCorsHeaders(req),
      "Content-Type": "application/json",
    },
  });
}

export function jsonError(
  req: Request,
  status: number,
  code: string,
  message: string,
): Response {
  const payload: { ok: false; error: ApiErrorPayload } = {
    ok: false,
    error: { code, message },
  };
  return new Response(JSON.stringify(payload), {
    status,
    headers: {
      ...buildCorsHeaders(req),
      "Content-Type": "application/json",
    },
  });
}

export const badRequest = (req: Request, message: string, code = "BAD_REQUEST") =>
  jsonError(req, 400, code, message);

export const unauthorized = (
  req: Request,
  message = "Authentication required.",
  code = "UNAUTHORIZED",
) => jsonError(req, 401, code, message);

export const forbidden = (
  req: Request,
  message = "Insufficient permissions.",
  code = "FORBIDDEN",
) => jsonError(req, 403, code, message);

export const methodNotAllowed = (req: Request) =>
  jsonError(req, 405, "METHOD_NOT_ALLOWED", `Method ${req.method} is not allowed.`);

export const serverError = (
  req: Request,
  message = "Internal server error.",
  code = "INTERNAL_ERROR",
) => jsonError(req, 500, code, message);
