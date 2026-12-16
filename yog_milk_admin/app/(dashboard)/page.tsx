"use client";

import { useCallback, useEffect, useState } from "react";
import Link from "next/link";
import {
  Users,
  Milk,
  CheckCircle2,
  AlertCircle,
  FileText,
  RotateCw,
  TrendingUp,
} from "lucide-react";
import { PageHeading } from "@/components/layout/PageHeading";
import { DashboardCharts } from "@/components/features/dashboard/DashboardCharts";
import { OperationalAlertsWidget } from "@/components/features/dashboard/OperationalAlertsWidget";
import { RecentOrdersWidget } from "@/components/features/dashboard/RecentOrdersWidget";
import { RecentActivitiesWidget } from "@/components/features/dashboard/RecentActivitiesWidget";
import { QuickActionsWidget } from "@/components/features/dashboard/QuickActionsWidget";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import {
  DashboardDateRange,
  LiveDashboardMetrics,
  SupabaseDashboardRepository,
} from "@/lib/repositories/dashboard-repository";
import { downloadCsvFile } from "@/lib/utils/export";
import { formatCurrency, cn } from "@/lib/utils";

const EMPTY_METRICS: LiveDashboardMetrics = {
  hubName: "—",
  ordersInRange: 0,
  ordersDeltaLabel: "—",
  awaitingActionCount: 0,
  processingCount: 0,
  deliveriesDueCount: 0,
  deliveriesDueAreas: 0,
  deliveredCount: 0,
  cancelledCount: 0,
  activeRetailersCount: 0,
  suspendedRetailersCount: 0,
  totalOrderValue: 0,
  avgBasketValue: 0,
  paymentsCollected: 0,
  paymentsCollectedPercent: 0,
  onlineCollected: 0,
  codCollected: 0,
  pendingPayments: 0,
  codPendingOrdersCount: 0,
  onlineVerifyingOrdersCount: 0,
};

export default function DashboardOverviewPage() {
  const [isInitialLoading, setIsInitialLoading] = useState(true);
  const [isRefreshing, setIsRefreshing] = useState(false);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [selectedRange, setSelectedRange] = useState<DashboardDateRange>("ALL_ORDERS");
  const [metrics, setMetrics] = useState<LiveDashboardMetrics>(EMPTY_METRICS);
  const [exportRows, setExportRows] = useState<(string | number | null)[][]>([]);
  const [lastSyncedLabel, setLastSyncedLabel] = useState("Live");

  const loadDashboard = useCallback(async () => {
    setLoadError(null);
    try {
      const repo = new SupabaseDashboardRepository(createSupabaseBrowserClient());
      const res = await repo.getOverview(selectedRange);
      setMetrics(res.metrics);
      setExportRows(res.exportRows);
      setLastSyncedLabel("Live");
    } catch (err) {
      setLoadError(
        err instanceof Error ? err.message : "Unable to load dashboard metrics from Supabase."
      );
      setLastSyncedLabel("Sync error");
    } finally {
      setIsInitialLoading(false);
    }
  }, [selectedRange]);

  useEffect(() => {
    void loadDashboard();
    const repo = new SupabaseDashboardRepository(createSupabaseBrowserClient());
    return repo.subscribeRealtime(() => {
      void loadDashboard();
    });
  }, [loadDashboard]);

  const handleRefresh = async () => {
    setIsRefreshing(true);
    await loadDashboard();
    setLastSyncedLabel("Just now");
    setIsRefreshing(false);
  };

  const handleExportSummary = () => {
    downloadCsvFile(
      `yog-milk-dashboard-${selectedRange.toLowerCase()}-${new Date().toISOString().slice(0, 10)}.csv`,
      [
        "Order Code",
        "Retailer",
        "Area",
        "Order Status",
        "Payment Method",
        "Payment Status",
        "Total Payable (INR)",
        "Amount Paid (INR)",
        "Placed At",
      ],
      exportRows
    );
  };

  return (
    <div className="space-y-6">
      {/* Page Header */}
      <PageHeading
        title="Daily Dashboard"
        actions={
          <>
            <button
              type="button"
              onClick={() => void handleRefresh()}
              className="flex items-center gap-1.5 px-3 py-2 rounded-xl bg-white border border-dairy-subtle text-xs font-sans tabular-nums text-muted-foreground hover:text-dairy-dark transition-colors shadow-2xs"
            >
              <RotateCw
                className={cn("h-3.5 w-3.5 text-secondary", isRefreshing && "animate-spin")}
              />
              <span>{lastSyncedLabel}</span>
            </button>

            <select
              value={selectedRange}
              onChange={(e) => setSelectedRange(e.target.value as DashboardDateRange)}
              className="appearance-none bg-white border border-dairy-subtle text-dairy-dark text-xs font-semibold rounded-xl py-2 pl-3.5 pr-8 hover:border-primary focus:outline-none focus:ring-1 focus:ring-primary cursor-pointer shadow-2xs"
            >
              <option value="TODAY">Today (IST)</option>
              <option value="YESTERDAY">Yesterday (IST)</option>
              <option value="LAST_7_DAYS">Last 7 Days</option>
              <option value="ALL_ORDERS">All Orders</option>
            </select>

            <button
              type="button"
              onClick={handleExportSummary}
              disabled={exportRows.length === 0}
              className="flex items-center gap-2 px-3.5 py-2 bg-primary hover:bg-primary-container text-white rounded-xl transition-all text-xs font-bold shadow-sm active:scale-95 disabled:opacity-50"
            >
              <FileText className="h-3.5 w-3.5 text-secondary-container" />
              <span>Export Report</span>
            </button>
          </>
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
            onClick={() => void handleRefresh()}
            className="px-3 py-1.5 rounded-lg bg-white border border-rose-200 font-semibold text-rose-700 hover:bg-rose-100 shrink-0"
          >
            Retry
          </button>
        </div>
      )}

      {/* ===================================================================== */}
      {/* OPERATIONAL PIPELINE (6 Uniform Cards)                                */}
      {/* ===================================================================== */}
      {isInitialLoading ? (
        <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-4">
          {Array.from({ length: 6 }).map((_, idx) => (
            <div
              key={idx}
              className="h-28 rounded-2xl bg-white border border-dairy-subtle animate-pulse"
            />
          ))}
        </div>
      ) : (
      <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-4 items-stretch">
        {/* Metric 1: Orders */}
        <div className="bg-white p-4 rounded-2xl border border-dairy-subtle shadow-xs h-full flex flex-col justify-between">
          <h3 className="font-serif text-sm font-bold text-primary">Orders</h3>
          <div className="my-2 flex items-baseline justify-between gap-2">
            <span className="text-2xl font-bold font-sans tabular-nums text-primary">
              {metrics.ordersInRange}
            </span>
            <span className="text-[11px] font-semibold text-emerald-700 flex items-center shrink-0">
              <TrendingUp className="h-3 w-3 mr-0.5" />
              Active
            </span>
          </div>
          <span className="text-[11px] text-muted-foreground">{metrics.ordersDeltaLabel}</span>
        </div>

        {/* Metric 2: Needs Action */}
        <div className="bg-amber-50/40 p-4 rounded-2xl border border-amber-300 shadow-xs h-full flex flex-col justify-between">
          <h3 className="font-serif text-sm font-bold text-amber-900">Needs Action</h3>
          <div className="my-2 flex items-baseline justify-between gap-2">
            <span className="text-2xl font-bold font-sans tabular-nums text-amber-800">
              {metrics.awaitingActionCount}
            </span>
            <span className="text-[10px] px-2 py-0.5 rounded-full bg-amber-100 text-amber-800 font-bold shrink-0">
              Pending
            </span>
          </div>
          <span className="text-[11px] text-amber-900/80">Needs confirmation</span>
        </div>

        {/* Metric 3: Packing Orders */}
        <div className="bg-white p-4 rounded-2xl border border-dairy-subtle shadow-xs h-full flex flex-col justify-between">
          <h3 className="font-serif text-sm font-bold text-primary">Packing Orders</h3>
          <div className="my-2 flex items-baseline justify-between gap-2">
            <span className="text-2xl font-bold font-sans tabular-nums text-secondary">
              {metrics.processingCount}
            </span>
            <Milk className="h-4 w-4 text-secondary/80 shrink-0" />
          </div>
          <span className="text-[11px] text-muted-foreground">In preparation</span>
        </div>

        {/* Metric 4: Deliveries Pending */}
        <div className="bg-white p-4 rounded-2xl border border-dairy-subtle shadow-xs h-full flex flex-col justify-between">
          <h3 className="font-serif text-sm font-bold text-primary">Deliveries Due</h3>
          <div className="my-2 flex items-baseline justify-between gap-2">
            <span className="text-2xl font-bold font-sans tabular-nums text-primary">
              {metrics.deliveriesDueCount}
            </span>
            <span className="text-[10px] font-bold text-primary bg-primary/10 px-2 py-0.5 rounded-full shrink-0">
              {metrics.deliveriesDueAreas} Areas
            </span>
          </div>
          <span className="text-[11px] text-muted-foreground">Dispatch queue</span>
        </div>

        {/* Metric 5: Delivered */}
        <div className="bg-white p-4 rounded-2xl border border-dairy-subtle shadow-xs h-full flex flex-col justify-between">
          <h3 className="font-serif text-sm font-bold text-primary">Delivered</h3>
          <div className="my-2 flex items-baseline justify-between gap-2">
            <span className="text-2xl font-bold font-sans tabular-nums text-emerald-700">
              {metrics.deliveredCount}
            </span>
            <CheckCircle2 className="h-4 w-4 text-emerald-600 shrink-0" />
          </div>
          <span className="text-[11px] text-muted-foreground">{metrics.cancelledCount} cancelled</span>
        </div>

        {/* Metric 6: Active Shops */}
        <div className="bg-white p-4 rounded-2xl border border-dairy-subtle shadow-xs h-full flex flex-col justify-between">
          <h3 className="font-serif text-sm font-bold text-primary">Active Shops</h3>
          <div className="my-2 flex items-baseline justify-between gap-2">
            <span className="text-2xl font-bold font-sans tabular-nums text-primary">
              {metrics.activeRetailersCount}
            </span>
            <Users className="h-4 w-4 text-primary/70 shrink-0" />
          </div>
          <span className="text-[11px] text-muted-foreground">
            {metrics.suspendedRetailersCount} on hold
          </span>
        </div>
      </div>
      )}

      {/* ===================================================================== */}
      {/* FINANCIAL SEPARATION: ORDERS vs COLLECTED vs PENDING COD              */}
      {/* ===================================================================== */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-5 items-stretch">
        {/* Metric 7: Total Order Value */}
        <div className="bg-primary text-white p-5 rounded-2xl shadow-sm h-full flex flex-col justify-between">
          <div className="flex items-center justify-between gap-2">
            <h3 className="font-serif text-base font-bold text-white">
              Total Order Amount
            </h3>
            <span className="px-2.5 py-0.5 rounded-full bg-white/10 text-[11px] font-medium text-white shrink-0">
              {metrics.ordersDeltaLabel}
            </span>
          </div>

          <div className="my-4">
            <div className="text-3xl font-bold font-sans tabular-nums tracking-tight text-white">
              {formatCurrency(metrics.totalOrderValue)}
            </div>
            <p className="text-xs text-primary-on-container mt-1">
              {metrics.ordersInRange} non-cancelled orders
            </p>
          </div>

          <div className="pt-3 border-t border-white/15 flex items-center justify-between text-xs text-primary-on-container">
            <span>Avg. Order</span>
            <span className="font-bold font-sans tabular-nums text-white">
              {formatCurrency(metrics.avgBasketValue)}
            </span>
          </div>
        </div>

        {/* Metric 8: Payments Received */}
        <div className="bg-white p-5 rounded-2xl border border-emerald-200 shadow-xs h-full flex flex-col justify-between bg-gradient-to-br from-white to-emerald-50/40">
          <div className="flex items-center justify-between gap-2">
            <h3 className="font-serif text-base font-bold text-emerald-950">
              Payments Received
            </h3>
            <span className="px-2.5 py-0.5 rounded-full bg-emerald-100 text-emerald-800 text-[11px] font-bold flex items-center gap-1 shrink-0">
              <CheckCircle2 className="h-3 w-3" />
              {metrics.paymentsCollectedPercent}% Paid
            </span>
          </div>

          <div className="my-4">
            <div className="text-3xl font-bold font-sans tabular-nums text-emerald-900 tracking-tight">
              {formatCurrency(metrics.paymentsCollected)}
            </div>
            <div className="mt-2.5 space-y-1 text-xs">
              <div className="flex justify-between text-muted-foreground">
                <span>Online / Razorpay</span>
                <span className="font-bold font-sans tabular-nums text-dairy-dark">
                  {formatCurrency(metrics.onlineCollected)}
                </span>
              </div>
              <div className="flex justify-between text-muted-foreground">
                <span>COD / Cash</span>
                <span className="font-bold font-sans tabular-nums text-dairy-dark">
                  {formatCurrency(metrics.codCollected)}
                </span>
              </div>
            </div>
          </div>

          <div className="pt-3 border-t border-emerald-100 flex items-center justify-between text-xs text-muted-foreground">
            <span>{metrics.hubName}</span>
            <span className="text-emerald-700 font-semibold">Settled</span>
          </div>
        </div>

        {/* Metric 9: Payments Due */}
        <div className="bg-white p-5 rounded-2xl border border-amber-300 shadow-xs h-full flex flex-col justify-between bg-gradient-to-br from-white to-amber-50/50">
          <div className="flex items-center justify-between gap-2">
            <h3 className="font-serif text-base font-bold text-amber-950">
              Payments Due
            </h3>
            <span className="px-2.5 py-0.5 rounded-full bg-amber-100 text-amber-900 text-[11px] font-bold flex items-center gap-1 shrink-0">
              <AlertCircle className="h-3 w-3 text-amber-700" />
              Unpaid
            </span>
          </div>

          <div className="my-4">
            <div className="text-3xl font-bold font-sans tabular-nums text-amber-800 tracking-tight">
              {formatCurrency(metrics.pendingPayments)}
            </div>
            <div className="mt-2.5 space-y-1 text-xs text-amber-900/90 font-medium">
              <p className="flex items-center gap-1.5">
                <span className="w-1.5 h-1.5 rounded-full bg-amber-600 shrink-0" />
                {metrics.codPendingOrdersCount} COD orders pending
              </p>
              <p className="flex items-center gap-1.5">
                <span className="w-1.5 h-1.5 rounded-full bg-amber-600 shrink-0" />
                {metrics.onlineVerifyingOrdersCount} online payments verifying
              </p>
            </div>
          </div>

          <div className="pt-3 border-t border-amber-200/70 flex items-center justify-between text-xs">
            <span className="text-amber-900 font-medium">Blocks new orders</span>
            <Link
              href="/payments"
              className="text-secondary font-bold hover:underline shrink-0"
            >
              Record Cash →
            </Link>
          </div>
        </div>
      </div>

      {/* ===================================================================== */}
      {/* QUICK OPERATIONAL ACTIONS PANEL                                       */}
      {/* ===================================================================== */}
      <QuickActionsWidget />

      {/* ===================================================================== */}
      {/* CHARTS & OPERATIONAL ALERTS ROW                                       */}
      {/* ===================================================================== */}
      <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-stretch">
        <div className="lg:col-span-8">
          <DashboardCharts range={selectedRange} />
        </div>

        <div className="lg:col-span-4">
          <OperationalAlertsWidget />
        </div>
      </div>

      {/* ===================================================================== */}
      {/* LIVE ORDERS QUEUE & RECENT ACTIVITIES TIMELINE ROW                   */}
      {/* ===================================================================== */}
      <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-stretch">
        <div className="lg:col-span-8">
          <RecentOrdersWidget />
        </div>

        <div className="lg:col-span-4">
          <RecentActivitiesWidget />
        </div>
      </div>
    </div>
  );
}
