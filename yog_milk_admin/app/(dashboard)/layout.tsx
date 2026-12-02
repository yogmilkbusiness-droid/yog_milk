import { redirect } from "next/navigation";
import { AppShell } from "@/components/layout/AppShell";
import { createSupabaseServerClient } from "@/lib/supabase/server";
import { verifyActiveAdminSession } from "@/lib/auth/admin-rbac";

export const dynamic = "force-dynamic";

export default async function DashboardLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  const supabase = createSupabaseServerClient();
  const verification = await verifyActiveAdminSession(supabase);

  if (!verification.ok) {
    if (verification.reason === "INACTIVE_ADMIN") {
      redirect("/login?error=inactive");
    }
    if (
      verification.reason === "NO_ADMIN_ROLE" ||
      verification.reason === "MISSING_PROFILE"
    ) {
      redirect("/login?error=unauthorized");
    }
    redirect("/login");
  }

  return <AppShell>{children}</AppShell>;
}
