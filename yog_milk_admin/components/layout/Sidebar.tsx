"use client";

import { useCallback, useEffect, useState } from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import {
  LayoutDashboard,
  Users,
  Package,
  ShoppingCart,
  Truck,
  IndianRupee,
  FileText,
  Clock,
  BarChart3,
  Settings,
  ShieldCheck,
  Bell,
  LogOut,
  X,
} from "lucide-react";
import { useAdminAuth } from "@/components/auth/AuthContext";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import { SupabaseDashboardRepository } from "@/lib/repositories/dashboard-repository";
import { cn } from "@/lib/utils";

interface NavItem {
  title: string;
  href: string;
  icon: React.ComponentType<{ className?: string }>;
  badgeKey?: "orders" | "payments" | "deliveries";
  badgeVariant?: "saffron" | "amber" | "emerald";
}

const navItems: NavItem[] = [
  {
    title: "Daily Dashboard",
    href: "/",
    icon: LayoutDashboard,
  },
  {
    title: "Orders",
    href: "/orders",
    icon: ShoppingCart,
    badgeKey: "orders",
    badgeVariant: "saffron",
  },
  {
    title: "Payments & Cash (COD)",
    href: "/payments",
    icon: IndianRupee,
    badgeKey: "payments",
    badgeVariant: "amber",
  },
  {
    title: "Deliveries & Drivers",
    href: "/deliveries",
    icon: Truck,
    badgeKey: "deliveries",
    badgeVariant: "emerald",
  },
  {
    title: "Retail Shops",
    href: "/retailers",
    icon: Users,
  },
  {
    title: "Products",
    href: "/catalog",
    icon: Package,
  },
  {
    title: "Bills & Invoices",
    href: "/invoices",
    icon: FileText,
  },
  {
    title: "Reports",
    href: "/reports",
    icon: BarChart3,
  },
  {
    title: "Alerts & Updates",
    href: "/notifications",
    icon: Bell,
  },
  {
    title: "Ordering Hours",
    href: "/schedule",
    icon: Clock,
  },
  {
    title: "Activity History",
    href: "/audit",
    icon: ShieldCheck,
  },
  {
    title: "Settings & Staff",
    href: "/settings",
    icon: Settings,
  },
];

interface SidebarProps {
  onCloseMobile?: () => void;
}

export function Sidebar({ onCloseMobile }: SidebarProps) {
  const pathname = usePathname();
  const { user, logout } = useAdminAuth();
  const [counts, setCounts] = useState({ orders: 0, payments: 0, deliveries: 0 });

  const loadCounts = useCallback(async () => {
    try {
      const repo = new SupabaseDashboardRepository(createSupabaseBrowserClient());
      setCounts(await repo.getSidebarCounts());
    } catch {
      // Preserve last counts on transient error
    }
  }, []);

  useEffect(() => {
    void loadCounts();
    const repo = new SupabaseDashboardRepository(createSupabaseBrowserClient());
    return repo.subscribeRealtime(() => {
      void loadCounts();
    });
  }, [loadCounts]);

  return (
    <aside className="w-64 bg-primary text-white flex flex-col flex-shrink-0 h-screen sticky top-0 border-r border-primary-container z-40 select-none">
      {/* Brand Header */}
      <div className="px-5 py-4 border-b border-primary-container flex items-center justify-between">
        <div className="flex items-center gap-3 min-w-0">
          <div className="w-9 h-9 rounded-xl bg-white/10 border border-white/20 flex items-center justify-center shrink-0">
            {/* Sacred Milk Drop Lotus Brand Emblem */}
            <svg
              className="w-5 h-5 text-secondary-container"
              fill="currentColor"
              viewBox="0 0 24 24"
            >
              <path d="M12 2.69l5.66 5.66a8 8 0 1 1-11.31 0z" />
              <circle cx="12" cy="14" fill="#FFFCF6" r="3" />
            </svg>
          </div>
          <div className="flex flex-col min-w-0">
            <span className="font-serif text-lg font-bold tracking-wide text-white leading-tight">
              YOG MILK
            </span>
            <span className="text-[11px] text-primary-on-container font-medium leading-tight mt-0.5">
              Admin Panel
            </span>
          </div>
        </div>

        {/* Mobile Close Button */}
        {onCloseMobile && (
          <button
            type="button"
            onClick={onCloseMobile}
            className="lg:hidden p-1.5 rounded-lg text-primary-on-container hover:text-white hover:bg-white/10"
          >
            <X className="h-5 w-5" />
          </button>
        )}
      </div>

      {/* Nav List */}
      <nav className="flex-1 overflow-y-auto px-3 py-3 space-y-1">
        {navItems.map((item) => {
          const isActive =
            item.href === "/"
              ? pathname === "/"
              : pathname.startsWith(item.href);

          let badgeText: string | null = null;
          if (item.badgeKey === "orders" && counts.orders > 0) {
            badgeText = `${counts.orders}`;
          } else if (item.badgeKey === "payments" && counts.payments > 0) {
            badgeText = `${counts.payments}`;
          } else if (item.badgeKey === "deliveries" && counts.deliveries > 0) {
            badgeText = `${counts.deliveries}`;
          }

          let badgeBg = "bg-secondary text-white";
          if (item.badgeVariant === "amber") {
            badgeBg = "bg-amber-500/20 text-amber-300";
          } else if (item.badgeVariant === "emerald") {
            badgeBg = "bg-emerald-500/20 text-emerald-300";
          }

          return (
            <Link
              key={item.href}
              href={item.href}
              onClick={onCloseMobile}
              className={cn(
                "flex items-center justify-between gap-2 px-3 py-2.5 rounded-xl transition-all duration-150",
                isActive
                  ? "bg-primary-container text-white shadow-sm border-l-4 border-secondary-container pl-2"
                  : "text-primary-on-container hover:bg-primary-container/45 hover:text-white"
              )}
            >
              <div className="flex items-center gap-3 min-w-0">
                <item.icon
                  className={cn(
                    "h-4 w-4 flex-shrink-0",
                    isActive ? "text-secondary-container" : "text-primary-on-container"
                  )}
                />
                <span
                  className={cn(
                    "font-serif text-[13.5px] leading-snug tracking-wide truncate",
                    isActive ? "font-bold text-white" : "font-normal"
                  )}
                >
                  {item.title}
                </span>
              </div>
              {badgeText ? (
                <span
                  className={cn(
                    "text-[10px] font-bold px-2 py-0.5 rounded-full font-sans tabular-nums shrink-0",
                    badgeBg
                  )}
                >
                  {badgeText}
                </span>
              ) : isActive ? (
                <span className="w-1.5 h-1.5 rounded-full bg-secondary-container shrink-0" />
              ) : null}
            </Link>
          );
        })}
      </nav>

      {/* Footer Profile Pill & Sign Out */}
      <div className="p-3 border-t border-primary-container bg-primary/40">
        <div className="flex items-center justify-between px-2.5 py-2 rounded-xl bg-white/5 border border-white/10">
          <div className="flex items-center gap-2.5 min-w-0">
            <div className="w-8 h-8 rounded-full bg-secondary-container/20 border border-secondary-container/40 flex items-center justify-center font-bold text-secondary-container text-xs shrink-0">
              {user.avatarText}
            </div>
            <div className="min-w-0">
              <p className="font-serif text-xs font-bold text-white truncate">
                {user.name}
              </p>
              <p className="text-[10px] text-primary-on-container truncate">
                {user.roleLabel}
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={() => void logout()}
            title="Sign out"
            className="text-primary-on-container hover:text-white p-1.5 rounded-lg hover:bg-white/10 transition-colors shrink-0"
          >
            <LogOut className="h-4 w-4" />
          </button>
        </div>
      </div>
    </aside>
  );
}
