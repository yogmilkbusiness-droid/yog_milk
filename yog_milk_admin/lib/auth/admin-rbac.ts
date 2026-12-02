import { SupabaseClient, User } from "@supabase/supabase-js";
import { AdminRole } from "@/lib/contracts/settings";

export const APPROVED_ADMIN_ROLES: readonly AdminRole[] = [
  "SUPER_ADMIN",
  "DISPATCH_COORDINATOR",
  "ACCOUNTS_EXECUTIVE",
  "WAREHOUSE_SUPERVISOR",
] as const;

export function isApprovedAdminRole(value: unknown): value is AdminRole {
  return (
    typeof value === "string" &&
    (APPROVED_ADMIN_ROLES as readonly string[]).includes(value)
  );
}

export const ADMIN_ROLE_LABELS: Record<AdminRole, string> = {
  SUPER_ADMIN: "Master Admin · Ops Lead",
  DISPATCH_COORDINATOR: "Fleet & Route Dispatcher",
  ACCOUNTS_EXECUTIVE: "Accounts & Vault Reconciler",
  WAREHOUSE_SUPERVISOR: "Cold-Room & Intake Supervisor",
};

export interface AdminPermissions {
  canManageCatalog: boolean;
  canManageRetailers: boolean;
  canProgessOrders: boolean;
  canAssignDeliveries: boolean;
  canRecordPayments: boolean;
  canManageSchedule: boolean;
  canBroadcastNotifications: boolean;
  canViewAuditLogs: boolean;
  canManageSettings: boolean;
}

/**
 * UI-visibility permission helper aligned to PostgreSQL migration 20261201001400.
 * Never used as an authorization boundary; PostgreSQL RLS/RPCs are authoritative.
 */
export function getPermissionsForRole(role: AdminRole): AdminPermissions {
  return {
    canManageCatalog: role === "SUPER_ADMIN" || role === "WAREHOUSE_SUPERVISOR",
    canManageRetailers: role === "SUPER_ADMIN" || role === "ACCOUNTS_EXECUTIVE",
    canProgessOrders:
      role === "SUPER_ADMIN" ||
      role === "DISPATCH_COORDINATOR" ||
      role === "WAREHOUSE_SUPERVISOR",
    canAssignDeliveries:
      role === "SUPER_ADMIN" || role === "DISPATCH_COORDINATOR",
    canRecordPayments:
      role === "SUPER_ADMIN" || role === "ACCOUNTS_EXECUTIVE",
    canManageSchedule: role === "SUPER_ADMIN" || role === "DISPATCH_COORDINATOR",
    canBroadcastNotifications:
      role === "SUPER_ADMIN" || role === "DISPATCH_COORDINATOR",
    canViewAuditLogs: true,
    canManageSettings: role === "SUPER_ADMIN",
  };
}

export type AdminVerificationFailureReason =
  | "UNAUTHENTICATED"
  | "NO_ADMIN_ROLE"
  | "INACTIVE_ADMIN"
  | "MISSING_PROFILE"
  | "VERIFICATION_ERROR";

export type AdminVerificationResult =
  | {
      ok: true;
      user: User;
      role: AdminRole;
      fullName: string;
      email: string;
    }
  | {
      ok: false;
      reason: AdminVerificationFailureReason;
    };

/**
 * Verifies the caller via Supabase Auth `getUser()` (never trusting getSession() alone)
 * and confirms an active, approved role in `public.user_roles` + `public.profiles`.
 */
export async function verifyActiveAdminSession(
  supabase: SupabaseClient
): Promise<AdminVerificationResult> {
  const { data: authData, error: authError } = await supabase.auth.getUser();
  if (authError || !authData.user) {
    return { ok: false, reason: "UNAUTHENTICATED" };
  }

  const user = authData.user;

  const { data: roleRow, error: roleError } = await supabase
    .from("user_roles")
    .select("role, is_active")
    .eq("user_id", user.id)
    .maybeSingle();

  if (roleError) {
    return { ok: false, reason: "VERIFICATION_ERROR" };
  }

  if (!roleRow || !isApprovedAdminRole(roleRow.role)) {
    return { ok: false, reason: "NO_ADMIN_ROLE" };
  }

  if (!roleRow.is_active) {
    return { ok: false, reason: "INACTIVE_ADMIN" };
  }

  const { data: profileRow, error: profileError } = await supabase
    .from("profiles")
    .select("full_name, email")
    .eq("id", user.id)
    .maybeSingle();

  if (profileError || !profileRow) {
    return { ok: false, reason: "MISSING_PROFILE" };
  }

  return {
    ok: true,
    user,
    role: roleRow.role,
    fullName: profileRow.full_name,
    email: profileRow.email ?? user.email ?? "",
  };
}
