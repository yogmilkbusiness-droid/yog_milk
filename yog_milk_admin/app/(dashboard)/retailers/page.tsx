"use client";

import { useState, useMemo, useEffect, useCallback } from "react";
import Link from "next/link";
import {
  Users,
  Search,
  CheckCircle2,
  Clock,
  Lock,
  PauseCircle,
  FileDown,
  UserCheck,
  ChevronLeft,
  ChevronRight,
  X,
  AlertCircle,
  RefreshCw,
} from "lucide-react";
import { PageHeading } from "@/components/layout/PageHeading";
import {
  LiveRetailerRecord,
  RetailerApprovalStatus,
} from "@/lib/contracts/retailer";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import {
  RetailersError,
  SupabaseRetailersRepository,
} from "@/lib/repositories/retailers-repository";
import { RetailersService } from "@/lib/services/retailers-service";
import { downloadCsvFile } from "@/lib/mock/store-sync";
import {
  RetailerConfirmActionModal,
  SensitiveActionType,
} from "@/components/features/retailers/RetailerConfirmActionModal";
import { useAdminAuth } from "@/components/auth/AuthContext";
import { formatCurrency, cn } from "@/lib/utils";

type QuickFilter =
  | "ALL"
  | "WAITING_APPROVAL"
  | "APPROVED"
  | "SUSPENDED"
  | "BLOCKED"
  | "REJECTED";

const PAGE_SIZE = 8;

export default function RetailersListingPage() {
  const { permissions } = useAdminAuth();
  const canManageRetailers = permissions?.canManageRetailers ?? false;

  const [retailers, setRetailers] = useState<LiveRetailerRecord[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [loadError, setLoadError] = useState<string | null>(null);

  const [searchQuery, setSearchQuery] = useState("");
  const [quickFilter, setQuickFilter] = useState<QuickFilter>("ALL");
  const [areaFilter, setAreaFilter] = useState("ALL");
  const [sortBy, setSortBy] = useState<"recent" | "balance" | "orders">(
    "recent"
  );
  const [currentPage, setCurrentPage] = useState(1);

  const [actionTarget, setActionTarget] = useState<{
    retailer: LiveRetailerRecord;
    type: SensitiveActionType;
  } | null>(null);
  const [toastMsg, setToastMsg] = useState<string | null>(null);

  const getRetailersService = useCallback(() => {
    const supabase = createSupabaseBrowserClient();
    const repository = new SupabaseRetailersRepository(supabase);
    return new RetailersService(repository);
  }, []);

  const showToast = (msg: string) => {
    setToastMsg(msg);
    setTimeout(() => setToastMsg(null), 3500);
  };

  const loadRetailers = useCallback(async () => {
    setLoadError(null);
    setIsLoading(true);
    try {
      const data = await getRetailersService().listRetailers();
      setRetailers(data);
    } catch (err) {
      const msg =
        err instanceof RetailersError
          ? err.message
          : "Unable to load retailer accounts from Supabase.";
      setLoadError(msg);
    } finally {
      setIsLoading(false);
    }
  }, [getRetailersService]);

  useEffect(() => {
    void loadRetailers();
  }, [loadRetailers]);

  const areaOptions = useMemo(() => {
    const set = new Set<string>();
    for (const r of retailers) {
      if (r.area) set.add(r.area);
    }
    return Array.from(set).sort();
  }, [retailers]);

  const counts = useMemo(() => {
    return {
      all: retailers.length,
      pending: retailers.filter(
        (r) => r.approvalStatus === "WAITING_APPROVAL"
      ).length,
      approved: retailers.filter((r) => r.approvalStatus === "APPROVED")
        .length,
      suspended: retailers.filter((r) => r.approvalStatus === "SUSPENDED")
        .length,
      blocked: retailers.filter(
        (r) => r.approvalStatus === "BLOCKED" || r.hasPendingPaymentBlock
      ).length,
    };
  }, [retailers]);

  const filteredRetailers = useMemo(() => {
    let result = [...retailers];

    if (quickFilter !== "ALL") {
      if (quickFilter === "BLOCKED") {
        result = result.filter(
          (r) => r.approvalStatus === "BLOCKED" || r.hasPendingPaymentBlock
        );
      } else {
        result = result.filter((r) => r.approvalStatus === quickFilter);
      }
    }

    if (areaFilter !== "ALL") {
      result = result.filter((r) => r.area === areaFilter);
    }

    if (searchQuery.trim()) {
      const q = searchQuery.toLowerCase();
      result = result.filter(
        (r) =>
          r.businessName.toLowerCase().includes(q) ||
          r.ownerName.toLowerCase().includes(q) ||
          r.phone.toLowerCase().includes(q) ||
          r.accountCode.toLowerCase().includes(q) ||
          r.area.toLowerCase().includes(q) ||
          r.city.toLowerCase().includes(q)
      );
    }

    if (sortBy === "balance") {
      result.sort(
        (a, b) => Number(b.outstandingBalance) - Number(a.outstandingBalance)
      );
    } else if (sortBy === "orders") {
      result.sort((a, b) => b.totalOrdersCount - a.totalOrdersCount);
    } else {
      result.sort(
        (a, b) =>
          new Date(b.registeredAt).getTime() -
          new Date(a.registeredAt).getTime()
      );
    }

    return result;
  }, [retailers, quickFilter, areaFilter, searchQuery, sortBy]);

  const totalPages = Math.ceil(filteredRetailers.length / PAGE_SIZE) || 1;
  const paginatedRetailers = useMemo(() => {
    const start = (currentPage - 1) * PAGE_SIZE;
    return filteredRetailers.slice(start, start + PAGE_SIZE);
  }, [filteredRetailers, currentPage]);

  const handleConfirmAction = async (reason: string) => {
    if (!actionTarget) return;
    const { retailer, type } = actionTarget;

    let targetStatus: RetailerApprovalStatus = "APPROVED";
    if (type === "SUSPEND") targetStatus = "SUSPENDED";
    else if (type === "DEACTIVATE") targetStatus = "DEACTIVATED";
    else if (type === "REJECT") targetStatus = "REJECTED";
    else if (type === "ACTIVATE") targetStatus = "APPROVED";

    await getRetailersService().updateStatus(retailer.id, targetStatus, reason);
    await loadRetailers();
    showToast(`${retailer.businessName} status updated to ${targetStatus}.`);
  };

  const handleExportCsv = () => {
    downloadCsvFile(
      `yog-milk-retail-shops-${new Date().toISOString().slice(0, 10)}.csv`,
      [
        "ID",
        "Account Code",
        "Shop Name",
        "Owner Name",
        "Phone",
        "Area",
        "City",
        "Delivery Slot",
        "Status",
        "Total Orders",
        "Delivered Orders",
        "Billed (INR)",
        "Paid (INR)",
        "Due Balance (INR)",
        "FSSAI Number",
      ],
      filteredRetailers.map((r) => [
        r.id,
        r.accountCode,
        r.businessName,
        r.ownerName,
        r.phone,
        r.area,
        r.city,
        r.deliverySlot,
        r.approvalStatus,
        r.totalOrdersCount,
        r.deliveredOrdersCount,
        r.totalBilledValue,
        r.totalPaymentsReceived,
        r.outstandingBalance,
        r.fssaiNumber ?? "N/A",
      ])
    );
    showToast(`Downloaded CSV with ${filteredRetailers.length} shop accounts.`);
  };

  const handleClearFilters = () => {
    setSearchQuery("");
    setQuickFilter("ALL");
    setAreaFilter("ALL");
    setCurrentPage(1);
  };

  return (
    <div className="space-y-6">
      {toastMsg && (
        <div className="fixed bottom-6 right-6 z-50 bg-primary text-white text-xs font-bold px-4 py-3 rounded-xl shadow-xl border border-primary-container animate-in fade-in slide-in-from-bottom-4">
          {toastMsg}
        </div>
      )}

      {/* Page Heading */}
      <PageHeading
        title="Retail Shops &amp; Approvals"
        description="Approve new shop accounts, check unpaid cash bills, and manage morning delivery status."
        badge={
          <span className="text-[11px] font-bold uppercase tracking-wider text-secondary bg-secondary/10 px-2.5 py-1 rounded-full border border-secondary/20">
            Shop Accounts
          </span>
        }
        breadcrumbs={[{ label: "Admin", href: "/" }, { label: "Retail Shops" }]}
        actions={
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={() => void loadRetailers()}
              disabled={isLoading}
              className="h-9 px-3 rounded-xl border border-dairy-subtle bg-white hover:bg-dairy-surface-low text-primary text-xs font-bold flex items-center gap-1.5 shadow-2xs transition-all disabled:opacity-50"
            >
              <RefreshCw
                className={cn(
                  "h-3.5 w-3.5 text-muted-foreground",
                  isLoading && "animate-spin"
                )}
              />
              <span>Refresh</span>
            </button>
            <button
              type="button"
              onClick={handleExportCsv}
              disabled={filteredRetailers.length === 0}
              className="h-9 px-3.5 rounded-xl border border-dairy-subtle bg-white hover:bg-dairy-surface-low text-primary text-xs font-bold flex items-center gap-1.5 shadow-2xs transition-all disabled:opacity-50"
            >
              <FileDown className="h-4 w-4 text-muted-foreground" />
              <span>Export CSV</span>
            </button>
            {canManageRetailers && counts.pending > 0 && (
              <button
                type="button"
                onClick={() => {
                  setQuickFilter("WAITING_APPROVAL");
                  const firstPending = retailers.find(
                    (r) => r.approvalStatus === "WAITING_APPROVAL"
                  );
                  if (firstPending) {
                    setActionTarget({
                      retailer: firstPending,
                      type: "ACTIVATE",
                    });
                  }
                }}
                className="h-9 px-3.5 rounded-xl bg-primary hover:bg-primary-container text-white text-xs font-bold flex items-center gap-1.5 shadow-xs transition-all"
              >
                <UserCheck className="h-4 w-4 text-secondary-container" />
                <span>Approve Waiting ({counts.pending})</span>
              </button>
            )}
          </div>
        }
      />

      {loadError && (
        <div className="p-4 rounded-2xl bg-rose-50 border border-rose-200 text-rose-800 text-xs flex items-center justify-between gap-4">
          <div className="flex items-center gap-2.5">
            <AlertCircle className="h-4 w-4 shrink-0 text-rose-600" />
            <span>{loadError}</span>
          </div>
          <button
            type="button"
            onClick={() => void loadRetailers()}
            className="px-3 py-1.5 rounded-lg bg-white border border-rose-200 font-semibold text-rose-700 hover:bg-rose-100 flex items-center gap-1.5 shrink-0"
          >
            <RefreshCw className="h-3.5 w-3.5" />
            <span>Retry</span>
          </button>
        </div>
      )}

      {/* QUICK METRIC FILTER STRIP */}
      <div className="grid grid-cols-2 md:grid-cols-5 gap-3">
        <button
          type="button"
          onClick={() => {
            setQuickFilter("ALL");
            setCurrentPage(1);
          }}
          className={cn(
            "p-3.5 rounded-2xl border text-left transition-all shadow-xs",
            quickFilter === "ALL"
              ? "bg-white border-primary ring-2 ring-primary/20 shadow-sm"
              : "bg-white border-dairy-subtle hover:border-primary/40"
          )}
        >
          <div className="flex items-center justify-between text-xs text-muted-foreground">
            <span>All Retailers</span>
            <Users className="h-4 w-4 text-muted-foreground" />
          </div>
          <div className="mt-2 flex items-baseline gap-2">
            <span className="font-serif text-2xl font-bold text-primary">
              {counts.all}
            </span>
            <span className="text-[11px] text-muted-foreground font-medium">
              accounts
            </span>
          </div>
        </button>

        <button
          type="button"
          onClick={() => {
            setQuickFilter("WAITING_APPROVAL");
            setCurrentPage(1);
          }}
          className={cn(
            "p-3.5 rounded-2xl border text-left transition-all shadow-xs relative overflow-hidden",
            quickFilter === "WAITING_APPROVAL"
              ? "bg-amber-50/70 border-amber-400 ring-2 ring-amber-300"
              : "bg-amber-50/40 border-amber-300 hover:border-amber-400"
          )}
        >
          <div className="flex items-center justify-between text-xs font-bold text-amber-900">
            <span>Pending approval</span>
            <span className="flex h-2 w-2 relative">
              <span className="animate-ping absolute inline-flex h-full w-full rounded-full bg-amber-500 opacity-75" />
              <span className="relative inline-flex rounded-full h-2 w-2 bg-amber-600" />
            </span>
          </div>
          <div className="mt-2 flex items-baseline gap-2">
            <span className="font-serif text-2xl font-bold text-amber-800">
              {counts.pending}
            </span>
            <span className="text-[10px] font-bold bg-amber-100 text-amber-900 px-1.5 py-0.5 rounded-md font-mono">
              Action Req.
            </span>
          </div>
        </button>

        <button
          type="button"
          onClick={() => {
            setQuickFilter("APPROVED");
            setCurrentPage(1);
          }}
          className={cn(
            "p-3.5 rounded-2xl border text-left transition-all shadow-xs",
            quickFilter === "APPROVED"
              ? "bg-white border-emerald-500 ring-2 ring-emerald-300 shadow-sm"
              : "bg-white border-dairy-subtle hover:border-emerald-400"
          )}
        >
          <div className="flex items-center justify-between text-xs text-muted-foreground">
            <span>Active</span>
            <span className="w-2 h-2 rounded-full bg-emerald-500" />
          </div>
          <div className="mt-2 flex items-baseline gap-2">
            <span className="font-serif text-2xl font-bold text-primary">
              {counts.approved}
            </span>
            <span className="text-[10px] bg-emerald-50 text-emerald-700 font-bold px-1.5 py-0.5 rounded-md font-mono">
              Dawn Active
            </span>
          </div>
        </button>

        <button
          type="button"
          onClick={() => {
            setQuickFilter("SUSPENDED");
            setCurrentPage(1);
          }}
          className={cn(
            "p-3.5 rounded-2xl border text-left transition-all shadow-xs",
            quickFilter === "SUSPENDED"
              ? "bg-white border-blue-500 ring-2 ring-blue-300 shadow-sm"
              : "bg-white border-dairy-subtle hover:border-primary/40"
          )}
        >
          <div className="flex items-center justify-between text-xs text-muted-foreground">
            <span>On hold</span>
            <PauseCircle className="h-4 w-4 text-muted-foreground" />
          </div>
          <div className="mt-2 flex items-baseline gap-2">
            <span className="font-serif text-2xl font-bold text-primary">
              {counts.suspended}
            </span>
            <span className="text-[11px] text-muted-foreground font-medium">
              paused
            </span>
          </div>
        </button>

        <button
          type="button"
          onClick={() => {
            setQuickFilter("BLOCKED");
            setCurrentPage(1);
          }}
          className={cn(
            "p-3.5 rounded-2xl border text-left transition-all shadow-xs",
            quickFilter === "BLOCKED"
              ? "bg-rose-50/70 border-rose-400 ring-2 ring-rose-300"
              : "bg-rose-50/40 border-rose-300 hover:border-rose-400"
          )}
        >
          <div className="flex items-center justify-between text-xs font-bold text-rose-800">
            <span>Payment blocked</span>
            <Lock className="h-4 w-4 text-rose-600" />
          </div>
          <div className="mt-2 flex items-baseline gap-2">
            <span className="font-serif text-2xl font-bold text-rose-700">
              {counts.blocked}
            </span>
            <span className="text-[10px] bg-rose-100 text-rose-900 font-bold px-1.5 py-0.5 rounded-md font-mono">
              Rule 4.4
            </span>
          </div>
        </button>
      </div>

      {/* SEARCH & FILTER TOOLBAR */}
      <div className="p-3.5 rounded-2xl bg-white border border-dairy-subtle shadow-xs flex flex-wrap items-center justify-between gap-3">
        <div className="flex flex-wrap items-center gap-2.5 flex-1 min-w-[280px]">
          <div className="relative w-full max-w-sm">
            <Search className="absolute left-3.5 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
            <input
              type="text"
              value={searchQuery}
              onChange={(e) => {
                setSearchQuery(e.target.value);
                setCurrentPage(1);
              }}
              placeholder="Search by owner, shop, phone, code, area, city..."
              className="w-full pl-9 pr-4 py-2 bg-dairy-surface-low border border-dairy-subtle rounded-xl text-xs font-medium text-dairy-dark focus:bg-white focus:border-primary outline-none transition-all"
            />
          </div>

          <div className="relative">
            <select
              value={areaFilter}
              onChange={(e) => {
                setAreaFilter(e.target.value);
                setCurrentPage(1);
              }}
              className="h-9 pl-3 pr-8 rounded-xl bg-dairy-surface-low border border-dairy-subtle text-xs font-semibold text-dairy-dark focus:border-primary outline-none appearance-none cursor-pointer"
            >
              <option value="ALL">All Areas (Live Locations)</option>
              {areaOptions.map((area) => (
                <option key={area} value={area}>
                  {area}
                </option>
              ))}
            </select>
          </div>

          {(searchQuery || quickFilter !== "ALL" || areaFilter !== "ALL") && (
            <button
              type="button"
              onClick={handleClearFilters}
              className="h-9 px-3 rounded-xl text-xs font-semibold text-muted-foreground hover:text-dairy-dark hover:bg-dairy-surface-low flex items-center gap-1 transition-colors"
            >
              <X className="h-3.5 w-3.5" />
              <span>Clear filters</span>
            </button>
          )}
        </div>

        <div className="flex items-center gap-2 text-xs">
          <span className="text-muted-foreground font-medium">Sort by:</span>
          <select
            value={sortBy}
            onChange={(e) =>
              setSortBy(e.target.value as "recent" | "balance" | "orders")
            }
            className="h-9 pl-3 pr-7 rounded-xl bg-white border border-dairy-subtle text-xs font-bold text-primary focus:border-primary outline-none cursor-pointer"
          >
            <option value="recent">Most Recent Registration</option>
            <option value="balance">Outstanding Amount: High to Low</option>
            <option value="orders">Total Volume of Orders</option>
          </select>
        </div>
      </div>

      {/* RETAILERS TABLE SECTION */}
      <div className="bg-white rounded-2xl border border-dairy-subtle shadow-xs overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full text-left border-collapse text-xs">
            <thead>
              <tr className="bg-dairy-surface-low border-b border-dairy-subtle text-muted-foreground uppercase text-[10px] font-bold tracking-wider">
                <th className="py-3 px-4">Name &amp; Avatar</th>
                <th className="py-3 px-4">Business / Outlet</th>
                <th className="py-3 px-4">Contact &amp; Location</th>
                <th className="py-3 px-4">Status Chip</th>
                <th className="py-3 px-4">Total Orders</th>
                <th className="py-3 px-4">Outstanding Amount</th>
                <th className="py-3 px-4 text-right">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-dairy-subtle/70">
              {isLoading ? (
                Array.from({ length: 5 }).map((_, idx) => (
                  <tr key={idx} className="animate-pulse">
                    <td className="py-4 px-4">
                      <div className="h-4 w-32 bg-slate-200 rounded" />
                    </td>
                    <td className="py-4 px-4">
                      <div className="h-4 w-36 bg-slate-200 rounded" />
                    </td>
                    <td className="py-4 px-4">
                      <div className="h-4 w-28 bg-slate-200 rounded" />
                    </td>
                    <td className="py-4 px-4">
                      <div className="h-5 w-20 bg-slate-200 rounded-full" />
                    </td>
                    <td className="py-4 px-4">
                      <div className="h-4 w-16 bg-slate-200 rounded" />
                    </td>
                    <td className="py-4 px-4">
                      <div className="h-4 w-20 bg-slate-200 rounded" />
                    </td>
                    <td className="py-4 px-4 text-right">
                      <div className="h-6 w-24 bg-slate-200 rounded ml-auto" />
                    </td>
                  </tr>
                ))
              ) : retailers.length === 0 ? (
                <tr>
                  <td
                    colSpan={7}
                    className="py-12 text-center text-muted-foreground"
                  >
                    <Users className="h-8 w-8 text-muted-foreground/40 mx-auto mb-2" />
                    <p className="font-semibold text-dairy-dark">
                      No retailer accounts registered yet
                    </p>
                    <p className="text-[11px] mt-0.5">
                      Retailers onboard via the Flutter Phone + OTP registration flow.
                    </p>
                  </td>
                </tr>
              ) : paginatedRetailers.length === 0 ? (
                <tr>
                  <td
                    colSpan={7}
                    className="py-12 text-center text-muted-foreground"
                  >
                    <Users className="h-8 w-8 text-muted-foreground/40 mx-auto mb-2" />
                    <p className="font-semibold text-dairy-dark">
                      No retailers found matching criteria
                    </p>
                    <p className="text-[11px] mt-0.5">
                      Try adjusting your search query or status/area filters.
                    </p>
                  </td>
                </tr>
              ) : (
                paginatedRetailers.map((ret) => {
                  const initials = ret.ownerName
                    .split(" ")
                    .map((n) => n[0])
                    .join("")
                    .slice(0, 2)
                    .toUpperCase();

                  const isBlocked =
                    ret.approvalStatus === "BLOCKED" ||
                    ret.hasPendingPaymentBlock;
                  const isPending = ret.approvalStatus === "WAITING_APPROVAL";
                  const isSuspended = ret.approvalStatus === "SUSPENDED";
                  const isRejected = ret.approvalStatus === "REJECTED";
                  const isDeactivated = ret.approvalStatus === "DEACTIVATED";
                  const isApproved = ret.approvalStatus === "APPROVED";
                  const outstandingNum = Number(ret.outstandingBalance);

                  return (
                    <tr
                      key={ret.id}
                      className={cn(
                        "hover:bg-dairy-surface-low/60 transition-colors",
                        isBlocked && "bg-rose-50/20"
                      )}
                    >
                      <td className="py-3.5 px-4">
                        <div className="flex items-center gap-3">
                          <div
                            className={cn(
                              "w-9 h-9 rounded-full flex items-center justify-center font-bold text-xs shrink-0 shadow-xs",
                              isBlocked
                                ? "bg-rose-100 text-rose-800"
                                : isPending
                                  ? "bg-amber-100 text-amber-900"
                                  : isSuspended || isDeactivated
                                    ? "bg-dairy-surface-low text-muted-foreground"
                                    : "bg-primary text-white"
                            )}
                          >
                            {initials}
                          </div>
                          <div>
                            <Link
                              href={`/retailers/${ret.id}`}
                              className="font-bold text-primary hover:text-secondary hover:underline text-xs"
                            >
                              {ret.ownerName}
                            </Link>
                            <div className="text-[10px] text-muted-foreground font-mono">
                              ID: {ret.accountCode}
                            </div>
                          </div>
                        </div>
                      </td>

                      <td className="py-3.5 px-4">
                        <div className="font-semibold text-dairy-dark">
                          {ret.businessName}
                        </div>
                        <div className="text-[10px] text-muted-foreground">
                          Daily Demand:{" "}
                          <span className="font-bold text-primary">
                            {ret.dailyMilkDemandLiters}L
                          </span>
                        </div>
                      </td>

                      <td className="py-3.5 px-4">
                        <div className="font-mono text-dairy-dark">
                          {ret.phone}
                        </div>
                        <div className="text-[10px] text-muted-foreground truncate max-w-[200px]">
                          {ret.area}, {ret.city} • {ret.deliverySlot}
                        </div>
                      </td>

                      <td className="py-3.5 px-4">
                        {isBlocked ? (
                          <div className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-rose-50 border border-rose-200 text-rose-800 text-[10px] font-bold">
                            <Lock className="h-3 w-3 text-rose-600" />
                            <span>Payment Blocked</span>
                          </div>
                        ) : isPending ? (
                          <div className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-amber-50 border border-amber-300 text-amber-900 text-[10px] font-bold">
                            <Clock className="h-3 w-3 text-amber-600" />
                            <span>Pending Approval</span>
                          </div>
                        ) : isSuspended ? (
                          <div className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-dairy-surface-low border border-dairy-subtle text-muted-foreground text-[10px] font-bold">
                            <PauseCircle className="h-3 w-3" />
                            <span>On Hold</span>
                          </div>
                        ) : isDeactivated ? (
                          <div className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-slate-100 border border-slate-200 text-slate-600 text-[10px] font-bold">
                            <PauseCircle className="h-3 w-3" />
                            <span>Deactivated</span>
                          </div>
                        ) : isRejected ? (
                          <div className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-rose-50 border border-rose-200 text-rose-700 text-[10px] font-bold">
                            <X className="h-3 w-3" />
                            <span>Rejected</span>
                          </div>
                        ) : (
                          <div className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-emerald-50 border border-emerald-200 text-emerald-800 text-[10px] font-bold">
                            <CheckCircle2 className="h-3 w-3 text-emerald-600" />
                            <span>Active</span>
                          </div>
                        )}
                      </td>

                      <td className="py-3.5 px-4 font-mono font-medium text-dairy-dark">
                        {ret.totalOrdersCount} orders
                        <div className="text-[10px] text-muted-foreground font-normal">
                          {ret.deliveredOrdersCount} delivered
                        </div>
                      </td>

                      <td className="py-3.5 px-4">
                        {outstandingNum > 0 ? (
                          <div className="font-mono font-bold text-rose-700">
                            {formatCurrency(outstandingNum)}
                            <div className="text-[9px] text-rose-600 font-semibold uppercase">
                              Pending Due
                            </div>
                          </div>
                        ) : (
                          <div className="font-mono font-bold text-emerald-700">
                            ₹0.00
                            <div className="text-[9px] text-muted-foreground font-normal">
                              Settled
                            </div>
                          </div>
                        )}
                      </td>

                      <td className="py-3.5 px-4 text-right">
                        <div className="flex items-center justify-end gap-1.5">
                          <Link
                            href={`/retailers/${ret.id}`}
                            className="px-2.5 py-1 rounded-lg border border-dairy-subtle bg-white hover:bg-primary hover:text-white text-primary text-[11px] font-bold transition-colors shadow-2xs"
                          >
                            View 360°
                          </Link>

                          {canManageRetailers && isPending && (
                            <>
                              <button
                                type="button"
                                onClick={() =>
                                  setActionTarget({
                                    retailer: ret,
                                    type: "ACTIVATE",
                                  })
                                }
                                className="px-2.5 py-1 rounded-lg bg-amber-600 hover:bg-amber-700 text-white text-[11px] font-bold shadow-2xs"
                              >
                                Approve
                              </button>
                              <button
                                type="button"
                                onClick={() =>
                                  setActionTarget({
                                    retailer: ret,
                                    type: "REJECT",
                                  })
                                }
                                className="px-2 py-1 rounded-lg text-rose-600 hover:bg-rose-50 text-[11px] font-semibold"
                              >
                                Reject
                              </button>
                            </>
                          )}

                          {canManageRetailers && isApproved && (
                            <button
                              type="button"
                              onClick={() =>
                                setActionTarget({
                                  retailer: ret,
                                  type: "SUSPEND",
                                })
                              }
                              className="px-2 py-1 rounded-lg text-rose-600 hover:bg-rose-50 text-[11px] font-semibold"
                            >
                              Put on Hold
                            </button>
                          )}

                          {canManageRetailers &&
                            (isSuspended || isRejected || isDeactivated) && (
                              <button
                                type="button"
                                onClick={() =>
                                  setActionTarget({
                                    retailer: ret,
                                    type: "ACTIVATE",
                                  })
                                }
                                className="px-2 py-1 rounded-lg text-emerald-700 hover:bg-emerald-50 text-[11px] font-semibold"
                              >
                                Activate
                              </button>
                            )}
                        </div>
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>

        {/* PAGINATION BAR */}
        <div className="px-5 py-3.5 bg-dairy-surface-low border-t border-dairy-subtle flex items-center justify-between text-xs">
          <div className="text-muted-foreground">
            Showing{" "}
            <span className="font-bold text-dairy-dark">
              {filteredRetailers.length === 0
                ? 0
                : (currentPage - 1) * PAGE_SIZE + 1}
            </span>{" "}
            to{" "}
            <span className="font-bold text-dairy-dark">
              {Math.min(currentPage * PAGE_SIZE, filteredRetailers.length)}
            </span>{" "}
            of{" "}
            <span className="font-bold text-dairy-dark">
              {filteredRetailers.length}
            </span>{" "}
            retailer accounts
          </div>

          <div className="flex items-center gap-2">
            <button
              type="button"
              disabled={currentPage <= 1}
              onClick={() => setCurrentPage((p) => Math.max(1, p - 1))}
              className="p-1.5 rounded-lg border border-dairy-subtle bg-white text-dairy-dark hover:bg-dairy-surface-low disabled:opacity-40 transition-colors shadow-2xs"
            >
              <ChevronLeft className="h-4 w-4" />
            </button>
            <span className="font-mono font-bold text-primary px-2">
              Page {currentPage} of {totalPages}
            </span>
            <button
              type="button"
              disabled={currentPage >= totalPages}
              onClick={() =>
                setCurrentPage((p) => Math.min(totalPages, p + 1))
              }
              className="p-1.5 rounded-lg border border-dairy-subtle bg-white text-dairy-dark hover:bg-dairy-surface-low disabled:opacity-40 transition-colors shadow-2xs"
            >
              <ChevronRight className="h-4 w-4" />
            </button>
          </div>
        </div>
      </div>

      {actionTarget && (
        <RetailerConfirmActionModal
          retailer={actionTarget.retailer}
          actionType={actionTarget.type}
          isOpen={!!actionTarget}
          onClose={() => setActionTarget(null)}
          onConfirm={handleConfirmAction}
        />
      )}
    </div>
  );
}
