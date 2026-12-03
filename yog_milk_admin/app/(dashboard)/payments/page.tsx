"use client";

import { useState, useEffect, useCallback, useMemo, useRef } from "react";
import {
  IndianRupee,
  Search,
  Download,
  CheckCircle2,
  Clock,
  ShieldAlert,
  PlusCircle,
  Lock,
  Store,
  Eye,
  RefreshCw,
  ChevronRight,
  ChevronLeft,
  AlertCircle,
} from "lucide-react";
import { RecordCashPaymentParams } from "@/lib/contracts/payment";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import { useAdminAuth } from "@/components/auth/AuthContext";
import {
  LivePaymentRecord,
  PaymentDashboardStats,
  PaymentDetailResult,
  PaymentMethodFilter,
  PaymentStatusTab,
} from "@/lib/repositories/payments-repository";
import { PaymentsService } from "@/lib/services/payments-service";
import { RecordPaymentModal } from "@/components/features/payments/RecordPaymentModal";
import { PaymentDetailDrawer } from "@/components/features/payments/PaymentDetailDrawer";
import { downloadCsvFile } from "@/lib/mock/store-sync";
import { cn } from "@/lib/utils";

const INITIAL_STATS: PaymentDashboardStats = {
  pendingAmount: 0,
  pendingCount: 0,
  settledTodayAmount: 0,
  settledTodayCount: 0,
  processingCount: 0,
  blockedAccountsCount: 0,
  tabCounts: {
    all: 0,
    paid: 0,
    pending: 0,
    partiallyPaid: 0,
    processing: 0,
    refunded: 0,
    failed: 0,
  },
};

export default function PaymentsPage() {
  const { user, role, permissions } = useAdminAuth();
  const canRecordPayments = Boolean(permissions?.canRecordPayments);

  const service = useMemo(() => {
    const supabase = createSupabaseBrowserClient();
    return new PaymentsService(supabase);
  }, []);

  const [payments, setPayments] = useState<LivePaymentRecord[]>([]);
  const [pendingPayments, setPendingPayments] = useState<LivePaymentRecord[]>([]);
  const [stats, setStats] = useState<PaymentDashboardStats>(INITIAL_STATS);
  const [totalCount, setTotalCount] = useState(0);

  const [isLoading, setIsLoading] = useState(true);
  const [isRefreshing, setIsRefreshing] = useState(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  // Filters & Search
  const [searchQuery, setSearchQuery] = useState("");
  const [debouncedSearch, setDebouncedSearch] = useState("");
  const [statusTab, setStatusTab] = useState<PaymentStatusTab>("all");
  const [methodFilter, setMethodFilter] = useState<PaymentMethodFilter>("all");
  const [dateFilter, setDateFilter] = useState<"all" | "today" | "yesterday">("all");

  // Pagination
  const [currentPage, setCurrentPage] = useState(1);
  const pageSize = 8;

  // Record Payment Modal
  const [isRecordModalOpen, setIsRecordModalOpen] = useState(false);
  const [recordingTargetPayment, setRecordingTargetPayment] =
    useState<LivePaymentRecord | null>(null);

  // Payment Detail Drawer
  const [isDetailOpen, setIsDetailOpen] = useState(false);
  const [isDetailLoading, setIsDetailLoading] = useState(false);
  const [detailError, setDetailError] = useState<string | null>(null);
  const [paymentDetail, setPaymentDetail] = useState<PaymentDetailResult | null>(
    null
  );

  // Toast feedback
  const [toastMessage, setToastMessage] = useState<string | null>(null);
  const toastTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);

  const showToast = useCallback((msg: string) => {
    setToastMessage(msg);
    if (toastTimerRef.current) clearTimeout(toastTimerRef.current);
    toastTimerRef.current = setTimeout(() => {
      setToastMessage(null);
    }, 4000);
  }, []);

  useEffect(() => {
    const timer = setTimeout(() => {
      setDebouncedSearch(searchQuery);
    }, 250);
    return () => clearTimeout(timer);
  }, [searchQuery]);

  useEffect(() => {
    setCurrentPage(1);
  }, [debouncedSearch, statusTab, methodFilter, dateFilter]);

  const loadPayments = useCallback(
    async (opts?: { silent?: boolean }) => {
      if (opts?.silent) {
        setIsRefreshing(true);
      } else {
        setIsLoading(true);
      }
      setErrorMsg(null);
      try {
        const res = await service.listPayments({
          page: currentPage,
          pageSize,
          search: debouncedSearch,
          statusTab,
          methodFilter,
          dateFilter,
        });
        setPayments(res.payments);
        setTotalCount(res.totalCount);
        setPendingPayments(res.pendingPayments);
        setStats(res.stats);
      } catch (err) {
        setErrorMsg(
          err instanceof Error
            ? err.message
            : "Failed to load payments from Supabase."
        );
      } finally {
        setIsLoading(false);
        setIsRefreshing(false);
      }
    },
    [service, currentPage, pageSize, debouncedSearch, statusTab, methodFilter, dateFilter]
  );

  useEffect(() => {
    void loadPayments();
  }, [loadPayments]);

  useEffect(() => {
    const unsubscribe = service.subscribeToPaymentUpdates(() => {
      void loadPayments({ silent: true });
    });
    return unsubscribe;
  }, [service, loadPayments]);

  const totalPages = Math.max(1, Math.ceil(totalCount / pageSize));

  const handleOpenRecordPayment = (payment?: LivePaymentRecord) => {
    if (!canRecordPayments) {
      showToast(
        "Only Super Admin or Accounts Executive can record manual COD payments."
      );
      return;
    }
    setRecordingTargetPayment(payment || pendingPayments[0] || null);
    setIsRecordModalOpen(true);
  };

  const handleOpenDetail = async (payment: LivePaymentRecord) => {
    setIsDetailOpen(true);
    setIsDetailLoading(true);
    setDetailError(null);
    setPaymentDetail(null);
    try {
      const detail = await service.getPaymentDetail(payment.paymentUuid);
      setPaymentDetail(detail);
    } catch (err) {
      setDetailError(
        err instanceof Error
          ? err.message
          : "Unable to load payment transaction details."
      );
    } finally {
      setIsDetailLoading(false);
    }
  };

  const handleRecordPayment = async (params: RecordCashPaymentParams) => {
    const res = await service.recordManualPayment(params);
    await loadPayments({ silent: true });
    if (isDetailOpen && paymentDetail?.payment.orderId === params.orderId) {
      const refreshed = await service.getPaymentDetail(
        paymentDetail.payment.paymentUuid
      );
      setPaymentDetail(refreshed);
    }
    showToast(
      `Recorded ₹${params.amountCollected.toFixed(2)} for ${res.orderCode || "order"} (${res.paymentStatus}).`
    );
  };

  const exportLedger = () => {
    downloadCsvFile(
      `yog_milk_payments_${new Date().toISOString().slice(0, 10)}.csv`,
      [
        "Payment Code",
        "Order Code",
        "Shop Name",
        "Area",
        "Order Total (INR)",
        "Amount Paid (INR)",
        "Remaining Due (INR)",
        "Method",
        "Status",
        "Receipt / Reference",
        "Recorded By",
        "Date",
      ],
      payments.map((p) => [
        p.id,
        p.orderCode,
        p.retailerBusinessName,
        p.retailerArea,
        p.orderTotal.toFixed(2),
        p.amountReceived.toFixed(2),
        p.remainingBalance.toFixed(2),
        p.paymentMethod,
        p.paymentStatus,
        p.receiptNumber || p.transactionReference || "",
        p.recordedByAdminName || "",
        p.recordedAt,
      ])
    );
    showToast(`Downloaded CSV with ${payments.length} payment entries.`);
  };

  return (
    <div className="space-y-6 pb-12 animate-in fade-in duration-300">
      {/* Toast Notification */}
      {toastMessage && (
        <div className="fixed bottom-6 right-6 z-50 flex items-center gap-2.5 px-4 py-3 rounded-xl bg-primary text-white shadow-xl text-xs font-semibold animate-in slide-in-from-bottom-5">
          <CheckCircle2 className="h-4 w-4 text-emerald-400 shrink-0" />
          <span>{toastMessage}</span>
        </div>
      )}

      {/* Page Header */}
      <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-4 pb-3 border-b border-dairy-subtle">
        <div>
          <div className="flex items-center gap-2 text-xs font-medium text-muted-foreground mb-1">
            <span>Admin</span>
            <span>/</span>
            <span className="text-primary font-semibold">
              Payments &amp; Cash (COD)
            </span>
          </div>
          <h1 className="font-serif text-2xl lg:text-3xl font-bold text-primary tracking-tight">
            Payments &amp; Cash (COD)
          </h1>
          <p className="text-xs text-muted-foreground mt-0.5">
            Track online payments, mark Cash on Delivery paid, and inspect immutable payment transactions.
          </p>
        </div>

        <div className="flex items-center flex-wrap gap-2.5">
          <button
            type="button"
            onClick={() => void loadPayments({ silent: true })}
            disabled={isRefreshing}
            className="flex items-center gap-2 px-3 py-2 rounded-xl border border-dairy-subtle bg-white hover:bg-dairy-surface-low text-xs font-semibold text-dairy-dark shadow-2xs transition-colors disabled:opacity-50"
          >
            <RefreshCw
              className={cn("h-4 w-4 text-muted-foreground", isRefreshing && "animate-spin")}
            />
            <span>Refresh</span>
          </button>

          <button
            type="button"
            onClick={exportLedger}
            disabled={payments.length === 0}
            className="flex items-center gap-2 px-3.5 py-2 rounded-xl border border-dairy-subtle bg-white hover:bg-dairy-surface-low text-xs font-semibold text-dairy-dark shadow-2xs transition-colors disabled:opacity-50"
          >
            <Download className="h-4 w-4 text-muted-foreground" />
            <span>Export CSV</span>
          </button>

          {canRecordPayments ? (
            <button
              type="button"
              onClick={() => handleOpenRecordPayment()}
              disabled={pendingPayments.length === 0}
              className="flex items-center gap-2 px-4 py-2 rounded-xl bg-primary text-white hover:bg-primary-container text-xs font-bold shadow-md transition-all active:scale-95 disabled:opacity-50"
            >
              <PlusCircle className="h-4 w-4" />
              <span>+ Record Cash Paid</span>
            </button>
          ) : (
            <span className="inline-flex items-center gap-1.5 px-3 py-2 rounded-xl bg-dairy-surface-low border border-dairy-subtle text-[11px] font-semibold text-muted-foreground">
              <Lock className="h-3.5 w-3.5" />
              Read-only ({role ?? "Staff"})
            </span>
          )}
        </div>
      </div>

      {/* Policy Directive Banner */}
      <div className="p-4 rounded-xl border border-amber-200 bg-amber-50/70 flex items-start gap-3 shadow-2xs">
        <ShieldAlert className="h-5 w-5 text-amber-700 shrink-0 mt-0.5" />
        <div className="text-xs text-amber-900 leading-relaxed">
          <p className="font-bold">
            Rule 4.3 (Manual COD Recording) &amp; Rule 4.4 (The Single Pending-Payment Gate)
          </p>
          <p className="mt-0.5">
            Cash on Delivery orders remain strictly <strong>PENDING</strong> until physically verified and recorded here by an authorized Administrator (Super Admin or Accounts Executive). Retailers with an unresolved pending payment are strictly prohibited from placing new orders. Zero credit features are permanently enforced.
          </p>
        </div>
      </div>

      {/* Error State Banner */}
      {errorMsg && (
        <div className="p-4 rounded-xl border border-red-200 bg-red-50 flex items-center justify-between gap-4 text-xs text-red-900">
          <div className="flex items-center gap-2.5">
            <AlertCircle className="h-5 w-5 text-red-600 shrink-0" />
            <span>{errorMsg}</span>
          </div>
          <button
            type="button"
            onClick={() => void loadPayments()}
            className="px-3 py-1.5 rounded-lg bg-red-600 text-white font-bold hover:bg-red-700 transition-colors shrink-0"
          >
            Retry
          </button>
        </div>
      )}

      {/* Top Summary KPI Strip */}
      {isLoading ? (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
          {[0, 1, 2, 3].map((idx) => (
            <div
              key={idx}
              className="h-36 rounded-2xl bg-white border border-dairy-subtle p-5 animate-pulse space-y-3"
            >
              <div className="h-3 w-28 bg-dairy-surface rounded" />
              <div className="h-7 w-36 bg-dairy-surface rounded" />
              <div className="h-3 w-44 bg-dairy-surface rounded" />
            </div>
          ))}
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
          {/* Card 1: Pending Balance */}
          <div className="p-5 rounded-2xl bg-white border-2 border-amber-500/40 shadow-xs flex flex-col justify-between relative overflow-hidden">
            <div>
              <div className="flex items-center justify-between">
                <span className="text-xs font-bold text-amber-900 uppercase tracking-wider">
                  Pending Balances
                </span>
                <span className="w-8 h-8 rounded-lg bg-amber-100 flex items-center justify-center text-amber-700">
                  <Clock className="h-4 w-4" />
                </span>
              </div>
              <div className="mt-2.5 flex items-baseline gap-2">
                <span className="text-2xl font-bold font-mono text-primary">
                  ₹{stats.pendingAmount.toFixed(2)}
                </span>
                <span className="text-xs text-muted-foreground font-medium">
                  {stats.pendingCount} unpaid
                </span>
              </div>
              <p className="text-xs text-muted-foreground mt-1.5 flex items-center gap-1.5">
                <span className="w-1.5 h-1.5 rounded-full bg-amber-500"></span>
                <span>Pending driver handover or hub reconciliation</span>
              </p>
            </div>
            <div className="mt-4 pt-3 border-t border-amber-100 flex items-center justify-between text-xs text-amber-900 font-semibold">
              <span>Requires administrator recording</span>
              <ChevronRight className="h-4 w-4 text-amber-700" />
            </div>
          </div>

          {/* Card 2: Settled Paid Today */}
          <div className="p-5 rounded-2xl bg-white border border-dairy-subtle shadow-xs flex flex-col justify-between">
            <div>
              <div className="flex items-center justify-between">
                <span className="text-xs font-bold text-muted-foreground uppercase tracking-wider">
                  Settled Today
                </span>
                <span className="w-8 h-8 rounded-lg bg-emerald-50 flex items-center justify-center text-emerald-700">
                  <CheckCircle2 className="h-4 w-4" />
                </span>
              </div>
              <div className="mt-2.5 flex items-baseline gap-2">
                <span className="text-2xl font-bold font-mono text-emerald-800">
                  ₹{stats.settledTodayAmount.toFixed(2)}
                </span>
                <span className="text-xs text-emerald-700 font-semibold bg-emerald-50 px-1.5 py-0.5 rounded">
                  {stats.settledTodayCount} Today
                </span>
              </div>
              <p className="text-xs text-muted-foreground mt-1.5">
                Verified cash &amp; online settlements recorded today (IST).
              </p>
            </div>
            <div className="mt-4 pt-3 border-t border-dairy-subtle flex items-center justify-between text-xs text-muted-foreground">
              <span>{stats.tabCounts.paid} Total Paid</span>
              <span className="text-emerald-700 font-semibold">Live</span>
            </div>
          </div>

          {/* Card 3: Processing / Verification */}
          <div className="p-5 rounded-2xl bg-white border border-dairy-subtle shadow-xs flex flex-col justify-between">
            <div>
              <div className="flex items-center justify-between">
                <span className="text-xs font-bold text-muted-foreground uppercase tracking-wider">
                  In Verification
                </span>
                <span className="w-8 h-8 rounded-lg bg-blue-50 flex items-center justify-center text-blue-700">
                  <RefreshCw className="h-4 w-4" />
                </span>
              </div>
              <div className="mt-2.5 flex items-baseline gap-2">
                <span className="text-2xl font-bold font-mono text-primary">
                  {stats.processingCount} Transactions
                </span>
              </div>
              <p className="text-xs text-muted-foreground mt-1.5">
                Online checkouts awaiting gateway confirmation.
              </p>
            </div>
            <div className="mt-4 pt-3 border-t border-dairy-subtle flex items-center justify-between text-xs text-muted-foreground">
              <span>{stats.tabCounts.failed} Failed</span>
              <span>{stats.tabCounts.refunded} Refunded</span>
            </div>
          </div>

          {/* Card 4: Payment Pending Block Accounts */}
          <div className="p-5 rounded-2xl bg-white border border-dairy-subtle shadow-xs flex flex-col justify-between">
            <div>
              <div className="flex items-center justify-between">
                <span className="text-xs font-bold text-muted-foreground uppercase tracking-wider">
                  Payment Pending Block
                </span>
                <span className="w-8 h-8 rounded-lg bg-red-50 flex items-center justify-center text-red-600">
                  <Lock className="h-4 w-4" />
                </span>
              </div>
              <div className="mt-2.5 flex items-baseline gap-2">
                <span className="text-2xl font-bold font-mono text-primary">
                  {stats.blockedAccountsCount} Accounts
                </span>
                <span className="text-xs text-red-700 font-semibold bg-red-50 px-1.5 py-0.5 rounded">
                  Order Blocked
                </span>
              </div>
              <p className="text-xs text-muted-foreground mt-1.5">
                New orders blocked until full unpaid balance is recorded.
              </p>
            </div>
            <div className="mt-4 pt-3 border-t border-dairy-subtle flex items-center justify-between text-xs text-red-700 font-semibold">
              <span>Rule 4.4 Enforced</span>
            </div>
          </div>
        </div>
      )}

      {/* PAYMENT PENDING BLOCK ACCOUNTS PANEL */}
      {!isLoading && pendingPayments.length > 0 && (
        <div className="bg-white rounded-2xl border border-amber-500/40 shadow-xs overflow-hidden">
          <div className="p-4 md:px-6 bg-amber-50/70 border-b border-amber-200 flex flex-col sm:flex-row sm:items-center justify-between gap-3">
            <div className="flex items-center gap-3">
              <div className="w-9 h-9 rounded-xl bg-amber-100 text-amber-900 flex items-center justify-center shrink-0">
                <Lock className="h-5 w-5" />
              </div>
              <div>
                <h2 className="text-base font-bold text-dairy-dark flex items-center gap-2">
                  Unpaid &amp; Pending Balance Queue
                  <span className="text-xs bg-red-100 text-red-800 px-2 py-0.5 rounded-full font-bold">
                    {pendingPayments.length} Pending
                  </span>
                </h2>
                <p className="text-xs text-muted-foreground">
                  Orders with remaining balance due. Recording full settlement automatically clears Rule 4.4 holds.
                </p>
              </div>
            </div>
            <div className="text-xs text-muted-foreground font-mono">
              Live database trigger active
            </div>
          </div>

          <div className="divide-y divide-dairy-subtle">
            {pendingPayments.map((p) => (
              <div
                key={p.paymentUuid}
                className="p-4 md:px-6 flex flex-col lg:flex-row lg:items-center justify-between gap-4 hover:bg-dairy-surface-low/50 transition-colors"
              >
                <div className="flex items-start gap-4">
                  <div className="w-10 h-10 rounded-xl bg-dairy-surface-low border border-dairy-subtle flex items-center justify-center text-primary shrink-0 mt-0.5">
                    <Store className="h-5 w-5" />
                  </div>
                  <div>
                    <div className="flex items-center gap-2.5 flex-wrap">
                      <span className="text-sm font-bold text-dairy-dark">
                        {p.retailerBusinessName}
                      </span>
                      <span className="text-xs text-muted-foreground font-medium">
                        ({p.retailerOwnerName || "Owner"})
                      </span>
                      <span className="px-2 py-0.5 rounded bg-dairy-surface text-primary font-mono text-xs font-semibold border border-dairy-subtle">
                        {p.orderCode}
                      </span>
                    </div>
                    <div className="flex items-center gap-3 mt-1.5 text-xs text-muted-foreground flex-wrap">
                      <span className="font-bold text-red-600 font-mono">
                        Remaining Due: ₹{p.remainingBalance.toFixed(2)}
                      </span>
                      <span>•</span>
                      <span className="text-amber-900 bg-amber-100 px-2 py-0.5 rounded font-medium">
                        Age: {p.overdueDays || 1} Day(s)
                      </span>
                      {p.hasPendingPaymentBlock && (
                        <>
                          <span>•</span>
                          <span className="text-red-700 font-semibold flex items-center gap-1">
                            <Lock className="h-3 w-3" />
                            Checkout restricted
                          </span>
                        </>
                      )}
                    </div>
                  </div>
                </div>

                <div className="flex items-center gap-2.5 self-end lg:self-center shrink-0">
                  <button
                    type="button"
                    onClick={() => void handleOpenDetail(p)}
                    className="px-3 py-2 rounded-xl border border-dairy-subtle bg-white hover:bg-dairy-surface-low text-xs font-semibold text-dairy-dark flex items-center gap-1.5"
                  >
                    <Eye className="h-3.5 w-3.5" />
                    <span>Inspect</span>
                  </button>
                  {canRecordPayments && (
                    <button
                      type="button"
                      onClick={() => handleOpenRecordPayment(p)}
                      className="px-4 py-2 rounded-xl bg-primary text-white hover:bg-primary-container text-xs font-bold flex items-center gap-1.5 transition-all shadow-2xs"
                    >
                      <CheckCircle2 className="h-4 w-4" />
                      <span>Record Payment</span>
                    </button>
                  )}
                </div>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Main Payments Ledger Table Card */}
      <div className="bg-white rounded-2xl border border-dairy-subtle shadow-xs overflow-hidden">
        {/* Table Toolbar */}
        <div className="p-4 sm:px-6 sm:py-4 border-b border-dairy-subtle flex flex-col xl:flex-row xl:items-center justify-between gap-4 bg-white">
          <div className="flex items-center gap-2 flex-wrap">
            {[
              { id: "all", label: "All", count: stats.tabCounts.all },
              { id: "paid", label: "Paid", count: stats.tabCounts.paid },
              { id: "pending", label: "Pending", count: stats.tabCounts.pending },
              {
                id: "partially_paid",
                label: "Partial",
                count: stats.tabCounts.partiallyPaid,
              },
              {
                id: "processing",
                label: "Processing",
                count: stats.tabCounts.processing,
              },
              { id: "refunded", label: "Refunded", count: stats.tabCounts.refunded },
            ].map((tab) => {
              const isActive = statusTab === tab.id;
              return (
                <button
                  key={tab.id}
                  type="button"
                  onClick={() => setStatusTab(tab.id as PaymentStatusTab)}
                  className={cn(
                    "px-3 py-1.5 rounded-xl text-xs font-bold transition-all flex items-center gap-1.5",
                    isActive
                      ? "bg-primary text-white shadow-2xs"
                      : "text-muted-foreground hover:text-dairy-dark hover:bg-dairy-surface-low"
                  )}
                >
                  <span>{tab.label}</span>
                  <span
                    className={cn(
                      "px-1.5 py-0.2 rounded-full text-[10px] font-mono",
                      isActive
                        ? "bg-white/20 text-white"
                        : "bg-dairy-surface text-muted-foreground"
                    )}
                  >
                    {tab.count}
                  </span>
                </button>
              );
            })}
          </div>

          <div className="flex flex-wrap items-center gap-2.5 text-xs">
            {/* Search */}
            <div className="relative w-full sm:w-60">
              <Search className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
              <input
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Search order, shop, receipt..."
                className="w-full pl-9 pr-3 py-1.5 text-xs rounded-xl border border-dairy-subtle bg-dairy-surface-low/50 text-dairy-dark placeholder:text-muted-foreground focus:outline-none focus:ring-1 focus:ring-primary"
              />
            </div>

            {/* Method filter */}
            <select
              value={methodFilter}
              onChange={(e) =>
                setMethodFilter(e.target.value as PaymentMethodFilter)
              }
              className="bg-dairy-surface-low/50 border border-dairy-subtle rounded-xl text-xs py-1.5 px-3 text-dairy-dark focus:outline-none focus:ring-1 focus:ring-primary"
            >
              <option value="all">All Methods</option>
              <option value="COD">Cash on Delivery (COD)</option>
              <option value="ONLINE">Razorpay Online</option>
              <option value="UPI">Direct UPI / QR</option>
              <option value="BANK_TRANSFER">Bank Transfer (NEFT)</option>
            </select>

            {/* Date filter */}
            <select
              value={dateFilter}
              onChange={(e) =>
                setDateFilter(e.target.value as "all" | "today" | "yesterday")
              }
              className="bg-dairy-surface-low/50 border border-dairy-subtle rounded-xl text-xs py-1.5 px-3 text-dairy-dark focus:outline-none focus:ring-1 focus:ring-primary"
            >
              <option value="all">All Dates</option>
              <option value="today">Today (IST)</option>
              <option value="yesterday">Yesterday (IST)</option>
            </select>
          </div>
        </div>

        {/* Payments Table */}
        <div className="overflow-x-auto">
          <table className="w-full text-left border-collapse text-xs">
            <thead>
              <tr className="bg-dairy-surface-low text-muted-foreground uppercase text-[10px] font-bold tracking-wider border-b border-dairy-subtle">
                <th className="py-3 px-6">Payment Code &amp; Date</th>
                <th className="py-3 px-4">Order Reference</th>
                <th className="py-3 px-4">Customer &amp; Area</th>
                <th className="py-3 px-4">Paid / Total</th>
                <th className="py-3 px-4">Method &amp; Receipt</th>
                <th className="py-3 px-4">Status</th>
                <th className="py-3 px-4">Audit / Block</th>
                <th className="py-3 px-6 text-right">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-dairy-subtle">
              {isLoading ? (
                Array.from({ length: 5 }).map((_, idx) => (
                  <tr key={idx} className="animate-pulse">
                    <td colSpan={8} className="py-4 px-6">
                      <div className="h-5 bg-dairy-surface rounded w-full" />
                    </td>
                  </tr>
                ))
              ) : payments.length === 0 ? (
                <tr>
                  <td
                    colSpan={8}
                    className="py-12 text-center text-muted-foreground"
                  >
                    <IndianRupee className="h-10 w-10 text-muted-foreground/40 mx-auto mb-2" />
                    <p className="font-semibold text-dairy-dark text-sm">
                      No payment records found
                    </p>
                    <p className="text-xs text-muted-foreground mt-0.5">
                      Try adjusting search filters or switching status tabs.
                    </p>
                  </td>
                </tr>
              ) : (
                payments.map((p) => (
                  <tr
                    key={p.paymentUuid}
                    className={cn(
                      "hover:bg-dairy-surface-low/60 transition-colors",
                      (p.paymentStatus === "PENDING" ||
                        p.paymentStatus === "PARTIALLY_PAID") &&
                        "bg-amber-50/20"
                    )}
                  >
                    {/* Payment ID & Date */}
                    <td className="py-3.5 px-6">
                      <div className="font-mono font-bold text-primary">
                        {p.id}
                      </div>
                      <div className="text-[11px] text-muted-foreground">
                        {p.recordedAt}
                      </div>
                    </td>

                    {/* Order Reference */}
                    <td className="py-3.5 px-4">
                      <div className="font-mono font-bold text-secondary">
                        {p.orderCode}
                      </div>
                      {p.consignmentId && (
                        <div className="text-[10px] font-mono text-muted-foreground">
                          {p.consignmentId}
                        </div>
                      )}
                    </td>

                    {/* Customer & Area */}
                    <td className="py-3.5 px-4">
                      <div className="font-bold text-dairy-dark">
                        {p.retailerBusinessName}
                      </div>
                      <div className="text-[11px] text-muted-foreground">
                        {p.retailerOwnerName || "Owner"} · {p.retailerArea}
                      </div>
                    </td>

                    {/* Paid / Total */}
                    <td className="py-3.5 px-4 font-mono">
                      <div className="font-bold text-dairy-dark">
                        ₹{p.orderTotal.toFixed(2)}
                      </div>
                      <div className="text-[10px] text-muted-foreground">
                        Paid: ₹{p.amountReceived.toFixed(2)}
                      </div>
                    </td>

                    {/* Method & Receipt */}
                    <td className="py-3.5 px-4">
                      <span className="font-medium text-dairy-dark">
                        {p.paymentMethod === "COD"
                          ? "Cash on Delivery"
                          : p.paymentMethod === "ONLINE"
                          ? "Razorpay Online"
                          : p.paymentMethod === "UPI"
                          ? "Direct UPI / QR"
                          : "Bank Transfer"}
                      </span>
                      {p.transactionReference && (
                        <div className="text-[10px] font-mono text-muted-foreground truncate max-w-[140px]">
                          {p.transactionReference}
                        </div>
                      )}
                      {p.receiptNumber && (
                        <div className="text-[10px] font-mono text-emerald-800 font-bold">
                          {p.receiptNumber}
                        </div>
                      )}
                    </td>

                    {/* Status */}
                    <td className="py-3.5 px-4">
                      <span
                        className={cn(
                          "inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[10px] font-bold",
                          p.paymentStatus === "PAID" &&
                            "bg-emerald-100 text-emerald-800",
                          p.paymentStatus === "PENDING" &&
                            "bg-amber-100 text-amber-800",
                          p.paymentStatus === "PARTIALLY_PAID" &&
                            "bg-orange-100 text-orange-800",
                          p.paymentStatus === "PROCESSING" &&
                            "bg-blue-100 text-blue-800",
                          p.paymentStatus === "REFUNDED" &&
                            "bg-zinc-100 text-zinc-700",
                          p.paymentStatus === "FAILED" &&
                            "bg-red-100 text-red-800"
                        )}
                      >
                        ● {p.paymentStatus}
                      </span>
                    </td>

                    {/* Audit Status */}
                    <td className="py-3.5 px-4">
                      {p.hasPendingPaymentBlock ? (
                        <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[10px] font-bold bg-red-100 text-red-800">
                          <Lock className="h-3 w-3" />
                          Block Active
                        </span>
                      ) : p.recordedByAdminName ? (
                        <div className="text-[10px] text-muted-foreground">
                          Vault:{" "}
                          <strong className="text-dairy-dark">
                            {p.recordedByAdminName}
                          </strong>
                        </div>
                      ) : (
                        <span className="text-[10px] text-emerald-700 font-medium">
                          Clear
                        </span>
                      )}
                    </td>

                    {/* Actions */}
                    <td className="py-3.5 px-6 text-right">
                      <div className="inline-flex items-center gap-2">
                        <button
                          type="button"
                          onClick={() => void handleOpenDetail(p)}
                          className="px-2.5 py-1 rounded-lg border border-dairy-subtle bg-white hover:bg-dairy-surface-low text-dairy-dark text-[11px] font-semibold"
                        >
                          View
                        </button>
                        {canRecordPayments &&
                        p.remainingBalance > 0 &&
                        p.orderStatus !== "CANCELLED" ? (
                          <button
                            type="button"
                            onClick={() => handleOpenRecordPayment(p)}
                            className="px-3 py-1 rounded-lg bg-primary hover:bg-primary-container text-white text-[11px] font-bold shadow-2xs transition-all"
                          >
                            Record
                          </button>
                        ) : p.paymentStatus === "PAID" ? (
                          <span className="text-[11px] text-emerald-700 font-bold">
                            ✓ Settled
                          </span>
                        ) : null}
                      </div>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>

        {/* Pagination Footer */}
        <div className="px-6 py-4 border-t border-dairy-subtle flex flex-col sm:flex-row items-center justify-between gap-3 bg-white text-xs text-muted-foreground">
          <div>
            Showing <strong className="text-dairy-dark">{payments.length}</strong>{" "}
            of <strong className="text-dairy-dark">{totalCount}</strong> payment
            records
          </div>

          <div className="flex items-center gap-1.5">
            <button
              type="button"
              onClick={() => setCurrentPage((p) => Math.max(1, p - 1))}
              disabled={currentPage === 1 || isLoading}
              className="p-1.5 rounded-lg border border-dairy-subtle text-dairy-dark hover:bg-dairy-surface-low disabled:opacity-40 disabled:cursor-not-allowed transition-colors"
            >
              <ChevronLeft className="h-4 w-4" />
            </button>
            <span className="px-3 py-1 rounded-lg bg-primary text-white font-bold text-xs">
              Page {currentPage} of {totalPages}
            </span>
            <button
              type="button"
              onClick={() => setCurrentPage((p) => Math.min(totalPages, p + 1))}
              disabled={currentPage === totalPages || isLoading}
              className="p-1.5 rounded-lg border border-dairy-subtle text-dairy-dark hover:bg-dairy-surface-low disabled:opacity-40 disabled:cursor-not-allowed transition-colors"
            >
              <ChevronRight className="h-4 w-4" />
            </button>
          </div>
        </div>
      </div>

      {/* Record Payment Modal */}
      {isRecordModalOpen && (
        <RecordPaymentModal
          payment={recordingTargetPayment}
          pendingPayments={pendingPayments}
          adminId={user.id}
          adminName={user.name || "Authorized Admin"}
          isOpen={isRecordModalOpen}
          onClose={() => {
            setIsRecordModalOpen(false);
            setRecordingTargetPayment(null);
          }}
          onRecordPayment={handleRecordPayment}
        />
      )}

      {/* Payment Detail Drawer */}
      <PaymentDetailDrawer
        detail={paymentDetail}
        isOpen={isDetailOpen}
        isLoading={isDetailLoading}
        error={detailError}
        canRecordPayments={canRecordPayments}
        onClose={() => {
          setIsDetailOpen(false);
          setPaymentDetail(null);
          setDetailError(null);
        }}
        onRecordPaymentClick={() => {
          if (paymentDetail?.payment) {
            setIsDetailOpen(false);
            handleOpenRecordPayment(paymentDetail.payment);
          }
        }}
      />
    </div>
  );
}
