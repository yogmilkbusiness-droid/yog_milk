"use client";

import { useState, useEffect, useRef, useMemo } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import {
  Clock,
  Search,
  Menu,
  X,
  ShoppingCart,
  Users,
  Package,
  FileText,
} from "lucide-react";
import { NotificationPanel } from "./NotificationPanel";
import { ProfileMenu } from "./ProfileMenu";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import { SupabaseScheduleRepository } from "@/lib/repositories/schedule-repository";
import {
  calculateLiveGateStatus,
  ScheduleService,
  subscribeScheduleUpdated,
} from "@/lib/services/schedule-service";
import { getMockOrders } from "@/lib/mock/admin-orders-repo";
import { getMockRetailers } from "@/lib/mock/admin-retailers";
import { getMockProducts } from "@/lib/mock/admin-catalog";
import { getMockInvoices } from "@/lib/mock/admin-billing-repo";
import {
  GateCalculationResult,
  OrderingScheduleConfig,
} from "@/lib/contracts/schedule";
import { cn, formatCurrency } from "@/lib/utils";

interface HeaderProps {
  onToggleMobileSidebar?: () => void;
}

interface SearchHit {
  type: "Order" | "Shop" | "Product" | "Bill";
  id: string;
  title: string;
  subtitle: string;
  href: string;
}

export function Header({ onToggleMobileSidebar }: HeaderProps) {
  const router = useRouter();
  const [time, setTime] = useState<string>("");
  const [liveSchedule, setLiveSchedule] =
    useState<OrderingScheduleConfig | null>(null);
  const [scheduleLoadFailed, setScheduleLoadFailed] = useState(false);
  const [gateStatus, setGateStatus] = useState<GateCalculationResult | null>(
    null
  );
  const [searchQuery, setSearchQuery] = useState("");
  const [isSearchOpen, setIsSearchOpen] = useState(false);
  const searchInputRef = useRef<HTMLInputElement>(null);
  const searchWrapRef = useRef<HTMLDivElement>(null);

  const scheduleService = useMemo(
    () =>
      new ScheduleService(
        new SupabaseScheduleRepository(createSupabaseBrowserClient())
      ),
    []
  );

  useEffect(() => {
    let active = true;
    const fetchLiveSchedule = async () => {
      try {
        const cfg = await scheduleService.getSchedule();
        if (!active) return;
        setLiveSchedule(cfg);
        setScheduleLoadFailed(false);
        setGateStatus(calculateLiveGateStatus(cfg, new Date()));
      } catch {
        if (!active) return;
        setScheduleLoadFailed(true);
      }
    };
    void fetchLiveSchedule();
    const unsub = subscribeScheduleUpdated(() => {
      void fetchLiveSchedule();
    });
    return () => {
      active = false;
      unsub();
    };
  }, [scheduleService]);

  useEffect(() => {
    const syncClock = () => {
      const now = new Date();
      setTime(
        now.toLocaleTimeString("en-IN", {
          timeZone: "Asia/Kolkata",
          hour: "2-digit",
          minute: "2-digit",
          second: "2-digit",
          hour12: true,
        })
      );
      if (liveSchedule) {
        setGateStatus(calculateLiveGateStatus(liveSchedule, now));
      }
    };
    syncClock();
    const interval = setInterval(syncClock, 1000);
    return () => {
      clearInterval(interval);
    };
  }, [liveSchedule]);

  // Global ⌘K / Ctrl+K keyboard shortcut + click outside
  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === "k") {
        e.preventDefault();
        searchInputRef.current?.focus();
        setIsSearchOpen(true);
      } else if (e.key === "Escape") {
        setIsSearchOpen(false);
      }
    };
    const handleClickOutside = (e: MouseEvent) => {
      if (searchWrapRef.current && !searchWrapRef.current.contains(e.target as Node)) {
        setIsSearchOpen(false);
      }
    };
    window.addEventListener("keydown", handleKeyDown);
    document.addEventListener("mousedown", handleClickOutside);
    return () => {
      window.removeEventListener("keydown", handleKeyDown);
      document.removeEventListener("mousedown", handleClickOutside);
    };
  }, []);

  const searchResults = useMemo<SearchHit[]>(() => {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return [];

    const hits: SearchHit[] = [];

    getMockOrders().forEach((o) => {
      if (
        o.orderCode.toLowerCase().includes(q) ||
        o.retailerBusinessName.toLowerCase().includes(q) ||
        o.retailerPhone.toLowerCase().includes(q) ||
        (o.deliveryDriverName || "").toLowerCase().includes(q)
      ) {
        hits.push({
          type: "Order",
          id: o.id,
          title: `${o.orderCode} · ${o.retailerBusinessName}`,
          subtitle: `${o.orderStatus.replace(/_/g, " ")} · ${formatCurrency(o.totalPayable)}`,
          href: `/orders?id=${o.id}`,
        });
      }
    });

    getMockRetailers().forEach((r) => {
      if (
        r.businessName.toLowerCase().includes(q) ||
        r.ownerName.toLowerCase().includes(q) ||
        r.phone.toLowerCase().includes(q) ||
        r.area.toLowerCase().includes(q)
      ) {
        hits.push({
          type: "Shop",
          id: r.id,
          title: `${r.businessName} (${r.ownerName})`,
          subtitle: `${r.area}, ${r.city} · ${r.status}`,
          href: `/retailers/${r.id}`,
        });
      }
    });

    getMockProducts().forEach((p) => {
      if (
        p.name.toLowerCase().includes(q) ||
        p.sku.toLowerCase().includes(q) ||
        p.categoryName.toLowerCase().includes(q)
      ) {
        hits.push({
          type: "Product",
          id: p.id,
          title: `${p.name} (${p.packSize})`,
          subtitle: `${p.categoryName} · ${formatCurrency(p.price)}`,
          href: "/catalog",
        });
      }
    });

    getMockInvoices().forEach((inv) => {
      if (
        inv.invoiceNumber.toLowerCase().includes(q) ||
        inv.orderCode.toLowerCase().includes(q)
      ) {
        hits.push({
          type: "Bill",
          id: inv.invoiceNumber,
          title: `${inv.invoiceNumber} · ${inv.retailerBusinessName}`,
          subtitle: `Order ${inv.orderCode} · ${formatCurrency(inv.totalPayable)}`,
          href: "/invoices",
        });
      }
    });

    return hits.slice(0, 8);
  }, [searchQuery]);

  const isGateOpen = gateStatus ? gateStatus.isOpen : true;

  return (
    <header className="h-16 bg-white border-b border-dairy-subtle px-4 lg:px-8 flex items-center justify-between sticky top-0 z-30 shadow-sm">
      {/* Left: Mobile Menu Toggle & Global Search */}
      <div className="flex items-center gap-3 flex-1 max-w-xl" ref={searchWrapRef}>
        {/* Mobile Hamburger */}
        <button
          type="button"
          onClick={onToggleMobileSidebar}
          aria-label="Open sidebar"
          className="lg:hidden p-2 rounded-xl text-dairy-dark hover:bg-dairy-surface-low border border-dairy-subtle"
        >
          <Menu className="h-5 w-5" />
        </button>

        {/* Global Search Bar (with ⌘K shortcut & live results) */}
        <div className="relative w-full">
          <Search className="absolute left-3.5 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
          <input
            ref={searchInputRef}
            type="text"
            value={searchQuery}
            onFocus={() => setIsSearchOpen(true)}
            onChange={(e) => {
              setSearchQuery(e.target.value);
              setIsSearchOpen(true);
            }}
            onKeyDown={(e) => {
              if (e.key === "Enter" && searchResults.length > 0) {
                e.preventDefault();
                setIsSearchOpen(false);
                router.push(searchResults[0].href);
              }
            }}
            placeholder="Search order code (YM-2026-...), shop, phone, bill, or item..."
            className="w-full bg-dairy-surface-low border border-dairy-subtle rounded-xl pl-10 pr-16 py-2 text-xs font-medium placeholder:text-muted-foreground focus:outline-none focus:ring-2 focus:ring-primary focus:bg-white transition-all shadow-inner"
          />
          <div className="absolute right-3 top-1/2 -translate-y-1/2 flex items-center gap-1">
            {searchQuery ? (
              <button
                type="button"
                aria-label="Clear search"
                onClick={() => {
                  setSearchQuery("");
                  searchInputRef.current?.focus();
                }}
                className="p-0.5 rounded hover:bg-dairy-subtle text-muted-foreground"
              >
                <X className="h-3.5 w-3.5" />
              </button>
            ) : (
              <kbd className="pointer-events-none px-1.5 py-0.5 text-[10px] font-semibold text-muted-foreground bg-white rounded border border-dairy-subtle font-mono shadow-xs">
                ⌘K
              </kbd>
            )}
          </div>

          {isSearchOpen && searchQuery.trim().length > 0 && (
            <div className="absolute left-0 right-0 mt-2 bg-white rounded-2xl border border-dairy-subtle shadow-2xl overflow-hidden z-50">
              {searchResults.length === 0 ? (
                <div className="p-4 text-xs text-muted-foreground text-center">
                  No orders, shops, products, or bills match &ldquo;{searchQuery}&rdquo;.
                </div>
              ) : (
                <div className="divide-y divide-dairy-subtle/70 max-h-80 overflow-y-auto">
                  {searchResults.map((hit) => {
                    const Icon =
                      hit.type === "Order"
                        ? ShoppingCart
                        : hit.type === "Shop"
                        ? Users
                        : hit.type === "Product"
                        ? Package
                        : FileText;
                    return (
                      <Link
                        key={`${hit.type}-${hit.id}`}
                        href={hit.href}
                        onClick={() => setIsSearchOpen(false)}
                        className="flex items-center gap-3 px-4 py-2.5 hover:bg-dairy-surface-low transition-colors text-xs"
                      >
                        <div className="w-7 h-7 rounded-lg bg-primary/10 text-primary flex items-center justify-center shrink-0">
                          <Icon className="h-3.5 w-3.5" />
                        </div>
                        <div className="min-w-0 flex-1">
                          <div className="font-semibold text-dairy-dark truncate">
                            {hit.title}
                          </div>
                          <div className="text-[11px] text-muted-foreground truncate">
                            {hit.subtitle}
                          </div>
                        </div>
                        <span className="text-[10px] font-bold uppercase px-2 py-0.5 rounded bg-dairy-surface-low text-muted-foreground border border-dairy-subtle">
                          {hit.type}
                        </span>
                      </Link>
                    );
                  })}
                </div>
              )}
            </div>
          )}
        </div>
      </div>

      {/* Right Cluster: Schedule Status (Rule 4.1), IST Clock, Notifications, Profile */}
      <div className="flex items-center gap-3 sm:gap-4 pl-3 shrink-0">
        {/* Live Ordering Window Status Link (Rule 4.1: Automatic Schedule Only) */}
        <Link
          href="/schedule"
          title="Configure ordering schedule & holiday closures"
          className={cn(
            "hidden md:flex items-center gap-2 px-3 py-1.5 rounded-full border transition-colors shadow-xs text-xs font-medium",
            isGateOpen
              ? "bg-emerald-50 border-emerald-300 text-emerald-800 hover:bg-emerald-100"
              : "bg-rose-50 border-rose-300 text-rose-800 hover:bg-rose-100"
          )}
        >
          <span className="relative flex h-2.5 w-2.5">
            <span
              className={cn(
                "animate-ping absolute inline-flex h-full w-full rounded-full opacity-75",
                isGateOpen ? "bg-emerald-500" : "bg-rose-500"
              )}
            />
            <span
              className={cn(
                "relative inline-flex rounded-full h-2.5 w-2.5",
                isGateOpen ? "bg-emerald-600" : "bg-rose-600"
              )}
            />
          </span>
          <span>
            {scheduleLoadFailed
              ? "Schedule Unavailable"
              : !gateStatus
              ? "Checking Schedule..."
              : isGateOpen
              ? `Ordering Open · Closes ${gateStatus.nextClosingFormatted}`
              : `Ordering Closed · ${gateStatus.isExceptionClosure ? "Holiday" : `Next ${gateStatus.nextOpeningFormatted}`}`}
          </span>
          <span className="text-[10px] font-bold underline pl-1 border-l border-current/30 opacity-80">
            Schedule
          </span>
        </Link>

        {/* IST Clock */}
        <div className="hidden 2xl:flex items-center gap-1.5 text-xs text-muted-foreground font-mono bg-dairy-surface-low px-2.5 py-1.5 rounded-xl border border-dairy-subtle">
          <Clock className="h-3.5 w-3.5 text-primary" />
          <span>{time || "05:00:00 PM"} IST</span>
        </div>

        <div className="h-5 w-px bg-dairy-subtle hidden sm:block" />

        {/* Alerts & Updates Popover */}
        <NotificationPanel />

        <div className="h-5 w-px bg-dairy-subtle" />

        {/* Staff User Avatar & Dropdown Menu */}
        <ProfileMenu />
      </div>
    </header>
  );
}
