"use client";

import React, {
  createContext,
  useContext,
  useState,
  useEffect,
  useCallback,
} from "react";
import { useRouter } from "next/navigation";
import { AdminRole } from "@/lib/contracts/settings";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import {
  ADMIN_ROLE_LABELS,
  AdminPermissions,
  getPermissionsForRole,
  verifyActiveAdminSession,
} from "@/lib/auth/admin-rbac";

export interface AdminSessionUser {
  id: string;
  name: string;
  email: string;
  role: AdminRole | null;
  roleLabel: string;
  avatarText: string;
  hubName: string;
}

interface AuthContextType {
  user: AdminSessionUser;
  role: AdminRole | null;
  permissions: AdminPermissions | null;
  isAuthenticated: boolean;
  isLoading: boolean;
  refreshSession: () => Promise<void>;
  logout: () => Promise<void>;
}

const UNAUTHENTICATED_USER: AdminSessionUser = {
  id: "",
  name: "Unauthenticated",
  email: "",
  role: null,
  roleLabel: "Signed Out",
  avatarText: "--",
  hubName: "YOG MILK Central Hub",
};

const AuthContext = createContext<AuthContextType | undefined>(undefined);

function computeInitials(name: string): string {
  const parts = name
    .trim()
    .split(/\s+/)
    .filter(Boolean);
  if (parts.length === 0) return "YM";
  return parts
    .map((p) => p[0])
    .join("")
    .toUpperCase()
    .slice(0, 2);
}

export function AuthProvider({ children }: { children: React.ReactNode }) {
  const router = useRouter();
  const [user, setUser] = useState<AdminSessionUser>(UNAUTHENTICATED_USER);
  const [role, setRole] = useState<AdminRole | null>(null);
  const [isAuthenticated, setIsAuthenticated] = useState<boolean>(false);
  const [isLoading, setIsLoading] = useState<boolean>(true);

  const syncFromSupabase = useCallback(async () => {
    try {
      const supabase = createSupabaseBrowserClient();
      const result = await verifyActiveAdminSession(supabase);

      if (!result.ok) {
        if (result.reason !== "UNAUTHENTICATED") {
          await supabase.auth.signOut();
        }
        setUser(UNAUTHENTICATED_USER);
        setRole(null);
        setIsAuthenticated(false);
        return;
      }

      setRole(result.role);
      setIsAuthenticated(true);
      setUser({
        id: result.user.id,
        name: result.fullName,
        email: result.email,
        role: result.role,
        roleLabel: ADMIN_ROLE_LABELS[result.role],
        avatarText: computeInitials(result.fullName),
        hubName: "YOG MILK Central Hub",
      });
    } catch {
      setUser(UNAUTHENTICATED_USER);
      setRole(null);
      setIsAuthenticated(false);
    } finally {
      setIsLoading(false);
    }
  }, []);

  useEffect(() => {
    void syncFromSupabase();

    let subscription: { unsubscribe: () => void } | undefined;
    try {
      const supabase = createSupabaseBrowserClient();
      const { data } = supabase.auth.onAuthStateChange((event) => {
        if (
          event === "SIGNED_IN" ||
          event === "TOKEN_REFRESHED" ||
          event === "USER_UPDATED"
        ) {
          void syncFromSupabase();
        } else if (event === "SIGNED_OUT") {
          setUser(UNAUTHENTICATED_USER);
          setRole(null);
          setIsAuthenticated(false);
          setIsLoading(false);
        }
      });
      subscription = data.subscription;
    } catch {
      setIsLoading(false);
    }

    return () => {
      subscription?.unsubscribe();
    };
  }, [syncFromSupabase]);

  const logout = useCallback(async () => {
    try {
      const supabase = createSupabaseBrowserClient();
      await supabase.auth.signOut();
    } finally {
      setUser(UNAUTHENTICATED_USER);
      setRole(null);
      setIsAuthenticated(false);
      router.replace("/login");
      router.refresh();
    }
  }, [router]);

  const permissions = role ? getPermissionsForRole(role) : null;

  return (
    <AuthContext.Provider
      value={{
        user,
        role,
        permissions,
        isAuthenticated,
        isLoading,
        refreshSession: syncFromSupabase,
        logout,
      }}
    >
      {children}
    </AuthContext.Provider>
  );
}

export function useAdminAuth() {
  const context = useContext(AuthContext);
  if (!context) {
    throw new Error("useAdminAuth must be used within an AuthProvider");
  }
  return context;
}
