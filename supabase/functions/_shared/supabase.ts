import { createClient, SupabaseClient, User } from "npm:@supabase/supabase-js@2.49.1";

export type AdminRole =
  | "SUPER_ADMIN"
  | "DISPATCH_COORDINATOR"
  | "ACCOUNTS_EXECUTIVE"
  | "WAREHOUSE_SUPERVISOR";

export class EdgeAuthError extends Error {
  public readonly status: number;
  public readonly code: string;

  constructor(status: number, code: string, message: string) {
    super(message);
    this.name = "EdgeAuthError";
    this.status = status;
    this.code = code;
  }
}

export function getRequiredEnv(name: string): string {
  const value = Deno.env.get(name)?.trim();
  if (!value) {
    throw new EdgeAuthError(
      500,
      "MISSING_CONFIGURATION",
      `Server configuration error: missing ${name}.`,
    );
  }
  return value;
}

export function createUserClient(req: Request): SupabaseClient {
  const url = getRequiredEnv("SUPABASE_URL");
  const anonKey = getRequiredEnv("SUPABASE_ANON_KEY");
  const authHeader = req.headers.get("authorization") ?? "";

  return createClient(url, anonKey, {
    global: {
      headers: authHeader ? { Authorization: authHeader } : {},
    },
    auth: {
      persistSession: false,
      autoRefreshToken: false,
    },
  });
}

export function createServiceClient(): SupabaseClient {
  const url = getRequiredEnv("SUPABASE_URL");
  const serviceRoleKey = getRequiredEnv("SUPABASE_SERVICE_ROLE_KEY");

  return createClient(url, serviceRoleKey, {
    auth: {
      persistSession: false,
      autoRefreshToken: false,
    },
  });
}

export async function requireAuthenticatedUser(req: Request): Promise<{
  user: User;
  userClient: SupabaseClient;
}> {
  const authHeader = req.headers.get("authorization");
  if (!authHeader || !authHeader.toLowerCase().startsWith("bearer ")) {
    throw new EdgeAuthError(
      401,
      "MISSING_TOKEN",
      "Missing or invalid Authorization Bearer token.",
    );
  }

  const userClient = createUserClient(req);
  const { data, error } = await userClient.auth.getUser();
  if (error || !data.user) {
    throw new EdgeAuthError(
      401,
      "INVALID_TOKEN",
      "Invalid or expired authentication token.",
    );
  }

  return { user: data.user, userClient };
}

export async function requireAdminStaff(
  req: Request,
  allowedRoles?: AdminRole[],
): Promise<{
  user: User;
  role: AdminRole;
  serviceClient: SupabaseClient;
}> {
  const { user } = await requireAuthenticatedUser(req);
  const serviceClient = createServiceClient();

  const { data: roleRow, error } = await serviceClient
    .from("user_roles")
    .select("role, is_active")
    .eq("user_id", user.id)
    .maybeSingle();

  if (error) {
    throw new EdgeAuthError(
      500,
      "ROLE_LOOKUP_FAILED",
      "Unable to verify administrator role.",
    );
  }

  if (!roleRow || !roleRow.is_active) {
    throw new EdgeAuthError(
      403,
      "FORBIDDEN_ADMIN",
      "Active administrator role required.",
    );
  }

  const role = roleRow.role as AdminRole;
  if (allowedRoles && allowedRoles.length > 0 && !allowedRoles.includes(role)) {
    throw new EdgeAuthError(
      403,
      "INSUFFICIENT_ROLE",
      "Administrator role is not permitted for this operation.",
    );
  }

  return { user, role, serviceClient };
}

export async function requireApprovedRetailer(req: Request): Promise<{
  user: User;
  retailerId: string;
  serviceClient: SupabaseClient;
}> {
  const { user } = await requireAuthenticatedUser(req);
  const serviceClient = createServiceClient();

  const { data: retailer, error } = await serviceClient
    .from("retailers")
    .select("id, approval_status")
    .eq("user_id", user.id)
    .maybeSingle();

  if (error) {
    throw new EdgeAuthError(
      500,
      "RETAILER_LOOKUP_FAILED",
      "Unable to verify retailer account.",
    );
  }

  if (!retailer || retailer.approval_status !== "APPROVED") {
    throw new EdgeAuthError(
      403,
      "FORBIDDEN_RETAILER",
      "Approved retailer account required.",
    );
  }

  return { user, retailerId: retailer.id as string, serviceClient };
}
