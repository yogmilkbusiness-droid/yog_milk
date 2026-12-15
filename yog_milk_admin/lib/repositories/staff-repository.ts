import { SupabaseClient } from "@supabase/supabase-js";
import { AdminRole, AdminUser } from "@/lib/contracts/settings";
import {
  ADMIN_ROLE_LABELS,
  getPermissionsForRole,
} from "@/lib/auth/admin-rbac";

export class SupabaseStaffRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  async listStaff(): Promise<AdminUser[]> {
    const { data: roles, error: roleErr } = await this.supabase
      .from("user_roles")
      .select("user_id, role, is_active, created_at")
      .order("created_at", { ascending: true });

    if (roleErr) throw new Error(roleErr.message);

    const roleRows = (roles ?? []) as Array<{
      user_id: string;
      role: AdminRole;
      is_active: boolean;
      created_at?: string;
    }>;

    const userIds = roleRows.map((r) => r.user_id);
    const profileMap = new Map<string, { fullName: string; email: string }>();

    if (userIds.length > 0) {
      const { data: profiles } = await this.supabase
        .from("profiles")
        .select("id, full_name, email")
        .in("id", userIds);

      for (const p of profiles ?? []) {
        const row = p as { id: string; full_name?: string; email?: string };
        profileMap.set(row.id, {
          fullName: row.full_name?.trim() || "Admin Staff",
          email: row.email?.trim() || row.id,
        });
      }
    }

    return roleRows.map((r) => {
      const prof = profileMap.get(r.user_id);
      const name = prof?.fullName ?? "Admin Staff";
      const initials = name
        .split(" ")
        .map((n) => n[0])
        .join("")
        .toUpperCase()
        .slice(0, 2);

      return {
        id: r.user_id,
        name,
        email: prof?.email ?? r.user_id,
        role: r.role,
        roleLabel: ADMIN_ROLE_LABELS[r.role] ?? r.role,
        avatarInitials: initials || "YM",
        status: r.is_active ? "ACTIVE" : "INACTIVE",
        lastActive: r.created_at ?? new Date().toISOString(),
        permissions: getPermissionsForRole(r.role),
      };
    });
  }

  async updateStaffStatus(
    targetUserId: string,
    nextActive: boolean,
    actorUserId?: string | null
  ): Promise<void> {
    if (!nextActive && actorUserId && targetUserId === actorUserId) {
      throw new Error("You cannot deactivate your own active session.");
    }

    const staff = await this.listStaff();
    const target = staff.find((u) => u.id === targetUserId);
    if (!target) throw new Error("Staff member not found.");

    if (!nextActive && target.role === "SUPER_ADMIN" && target.status === "ACTIVE") {
      const activeSuperAdmins = staff.filter(
        (u) => u.role === "SUPER_ADMIN" && u.status === "ACTIVE"
      );
      if (activeSuperAdmins.length <= 1) {
        throw new Error(
          "Cannot deactivate the last active SUPER_ADMIN account."
        );
      }
    }

    const { error } = await this.supabase
      .from("user_roles")
      .update({ is_active: nextActive })
      .eq("user_id", targetUserId);

    if (error) throw new Error(error.message);
  }

  async updateStaffRole(
    targetUserId: string,
    nextRole: AdminRole
  ): Promise<void> {
    const staff = await this.listStaff();
    const target = staff.find((u) => u.id === targetUserId);
    if (!target) throw new Error("Staff member not found.");

    if (
      target.role === "SUPER_ADMIN" &&
      target.status === "ACTIVE" &&
      nextRole !== "SUPER_ADMIN"
    ) {
      const activeSuperAdmins = staff.filter(
        (u) => u.role === "SUPER_ADMIN" && u.status === "ACTIVE"
      );
      if (activeSuperAdmins.length <= 1) {
        throw new Error(
          "Cannot demote the last active SUPER_ADMIN account."
        );
      }
    }

    const { error } = await this.supabase
      .from("user_roles")
      .update({ role: nextRole })
      .eq("user_id", targetUserId);

    if (error) throw new Error(error.message);
  }
}
