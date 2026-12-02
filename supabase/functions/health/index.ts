import { handleCorsPreflight } from "../_shared/cors.ts";
import {
  jsonError,
  jsonSuccess,
  methodNotAllowed,
  serverError,
} from "../_shared/responses.ts";
import {
  EdgeAuthError,
  requireAdminStaff,
  requireAuthenticatedUser,
} from "../_shared/supabase.ts";

Deno.serve(async (req: Request) => {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;

  if (req.method !== "GET" && req.method !== "POST") {
    return methodNotAllowed(req);
  }

  try {
    const url = new URL(req.url);
    const scope = url.searchParams.get("scope");

    if (scope === "admin") {
      const { user, role } = await requireAdminStaff(req);
      return jsonSuccess(req, {
        status: "ok",
        scope: "admin",
        userId: user.id,
        role,
      });
    }

    const { user } = await requireAuthenticatedUser(req);
    return jsonSuccess(req, {
      status: "ok",
      scope: "authenticated",
      userId: user.id,
    });
  } catch (err) {
    if (err instanceof EdgeAuthError) {
      return jsonError(req, err.status, err.code, err.message);
    }
    return serverError(req);
  }
});
