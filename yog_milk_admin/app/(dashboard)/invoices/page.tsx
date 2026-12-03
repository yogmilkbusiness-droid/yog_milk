"use client";

import { useState, useEffect, useCallback, useMemo, useRef } from "react";
import {
  FileText,
  Search,
  Download,
  ShieldCheck,
  CheckCircle2,
  ChevronRight,
  ChevronLeft,
  RefreshCw,
  FilePlus2,
  AlertCircle,
  Lock,
} from "lucide-react";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import { useAdminAuth } from "@/components/auth/AuthContext";
import {
  EligibleOrderForInvoice,
  InvoiceDashboardStats,
  InvoiceDateFilter,
  InvoiceSortOrder,
  InvoiceStatusFilter,
  LiveCommercialInvoice,
} from "@/lib/repositories/invoices-repository";
import { PaymentTransactionEntry } from "@/lib/repositories/payments-repository";
import { InvoicesService } from "@/lib/services/invoices-service";
import { InvoicePreviewModal } from "@/components/features/invoices/InvoicePreviewModal";
import { GenerateInvoiceModal } from "@/components/features/invoices/GenerateInvoiceModal";
import { downloadTextFile } from "@/lib/mock/store-sync";
import { cn } from "@/lib/utils";

const INITIAL_STATS: InvoiceDashboardStats = {
  totalInvoices: 0,
  issuedCount: 0,
  paidCount: 0,
  voidedCount: 0,
  totalInvoicedAmount: 0,
  totalCollectedAmount: 0,
  totalBalanceDue: 0,
  thisMonthCount: 0,
  fssaiNumber: "",
  hubAddress: "",
};

export default function InvoicesPage() {
  const { user, role, permissions } = useAdminAuth();
  const canManageInvoices = Boolean(permissions?.canRecordPayments);

  const service = useMemo(() => {
    const supabase = createSupabaseBrowserClient();
    return new InvoicesService(supabase);
  }, []);

  const [invoices, setInvoices] = useState<LiveCommercialInvoice[]>([]);
  const [retailerOptions, setRetailerOptions] = useState<
    Array<{ id: string; businessName: string }>
  >([]);
  const [stats, setStats] = useState<InvoiceDashboardStats>(INITIAL_STATS);
  const [totalCount, setTotalCount] = useState(0);

  const [isLoading, setIsLoading] = useState(true);
  const [isRefreshing, setIsRefreshing] = useState(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  // Filters & Search
  const [searchQuery, setSearchQuery] = useState("");
  const [debouncedSearch, setDebouncedSearch] = useState("");
  const [statusTab, setStatusTab] = useState<InvoiceStatusFilter>("all");
  const [retailerFilter, setRetailerFilter] = useState<string>("all");
  const [dateFilter, setDateFilter] = useState<InvoiceDateFilter>("all");
  const [sortOrder, setSortOrder] = useState<InvoiceSortOrder>("newest");

  // Pagination
  const [currentPage, setCurrentPage] = useState(1);
  const pageSize = 8;

  // Preview Modal
  const [selectedInvoice, setSelectedInvoice] =
    useState<LiveCommercialInvoice | null>(null);
  const [selectedTransactions, setSelectedTransactions] = useState<
    PaymentTransactionEntry[]
  >([]);
  const [isLoadingDetail, setIsLoadingDetail] = useState(false);

  // Generate Modal
  const [isGenerateOpen, setIsGenerateOpen] = useState(false);
  const [eligibleOrders, setEligibleOrders] = useState<EligibleOrderForInvoice[]>([]);
  const [isLoadingEligible, setIsLoadingEligible] = useState(false);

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
    if (typeof window === "undefined") return;
    const params = new URLSearchParams(window.location.search);
    const initialSearch = params.get("search");
    if (initialSearch) {
      setSearchQuery(initialSearch);
      setDebouncedSearch(initialSearch);
    }
  }, []);

  useEffect(() => {
    const timer = setTimeout(() => setDebouncedSearch(searchQuery), 250);
    return () => clearTimeout(timer);
  }, [searchQuery]);

  useEffect(() => {
    setCurrentPage(1);
  }, [debouncedSearch, statusTab, retailerFilter, dateFilter, sortOrder]);

  const loadInvoices = useCallback(
    async (opts?: { silent?: boolean }) => {
      if (opts?.silent) {
        setIsRefreshing(true);
      } else {
        setIsLoading(true);
      }
      setErrorMsg(null);
      try {
        const res = await service.listInvoices({
          page: currentPage,
          pageSize,
          search: debouncedSearch,
          status: statusTab,
          retailerId: retailerFilter,
          dateFilter,
          sortOrder,
        });
        setInvoices(res.invoices);
        setTotalCount(res.totalCount);
        setRetailerOptions(res.retailerOptions);
        setStats(res.stats);
      } catch (err) {
        setErrorMsg(
          err instanceof Error
            ? err.message
            : "Failed to load invoices from Supabase."
        );
      } finally {
        setIsLoading(false);
        setIsRefreshing(false);
      }
    },
    [
      service,
      currentPage,
      pageSize,
      debouncedSearch,
      statusTab,
      retailerFilter,
      dateFilter,
      sortOrder,
    ]
  );

  useEffect(() => {
    void loadInvoices();
  }, [loadInvoices]);

  useEffect(() => {
    const unsub = service.subscribeToInvoiceUpdates(() => {
      void loadInvoices({ silent: true });
    });
    return unsub;
  }, [service, loadInvoices]);

  const totalPages = Math.max(1, Math.ceil(totalCount / pageSize));

  const handleOpenPreview = async (inv: LiveCommercialInvoice) => {
    setSelectedInvoice(inv);
    setSelectedTransactions([]);
    setIsLoadingDetail(true);
    try {
      const detail = await service.getInvoiceDetail(inv.id);
      setSelectedInvoice(detail.invoice);
      setSelectedTransactions(detail.transactions);
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : "Could not load full invoice detail."
      );
    } finally {
      setIsLoadingDetail(false);
    }
  };

  const handleOpenGenerateModal = async () => {
    setIsGenerateOpen(true);
    setIsLoadingEligible(true);
    try {
      const orders = await service.listEligibleOrdersWithoutInvoice();
      setEligibleOrders(orders);
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : "Failed to fetch eligible orders."
      );
    } finally {
      setIsLoadingEligible(false);
    }
  };

  const handleGenerateInvoice = async (orderId: string) => {
    const created = await service.generateInvoiceForOrder(orderId);
    const detail = await service.getInvoiceDetail(created.invoiceId);
    try {
      const path = await service.generateAndArchivePdf(detail.invoice);
      detail.invoice.pdfStoragePath = path;
      showToast(
        `Invoice ${created.invoiceNumber} ${
          created.alreadyExists ? "retrieved" : "issued"
        } and PDF archived.`
      );
    } catch (pdfErr) {
      showToast(
        `Invoice ${created.invoiceNumber} issued, but PDF archive failed: ${
          pdfErr instanceof Error ? pdfErr.message : "Storage error"
        }`
      );
    }
    await loadInvoices({ silent: true });
    setSelectedInvoice(detail.invoice);
    setSelectedTransactions(detail.transactions);
  };

  const handleArchivePdf = async (inv: LiveCommercialInvoice) => {
    const path = await service.generateAndArchivePdf(inv);
    setSelectedInvoice((prev) =>
      prev && prev.id === inv.id ? { ...prev, pdfStoragePath: path } : prev
    );
    await loadInvoices({ silent: true });
    showToast(`Archived PDF for ${inv.invoiceNumber} to private storage.`);
  };

  const handleOpenSignedPdf = async (inv: LiveCommercialInvoice) => {
    if (!inv.pdfStoragePath) return;
    const url = await service.getSignedPdfUrl(inv.pdfStoragePath);
    const link = document.createElement("a");
    link.href = url;
    link.target = "_blank";
    link.rel = "noopener noreferrer";
    link.download = `${inv.invoiceNumber}.pdf`;
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
  };

  const downloadSummaryBatch = () => {
    const content = invoices
      .map((inv) =>
        [
          `======================================================`,
          `${inv.firmName} — ${inv.billTitle} (Non-GST)`,
          `Invoice No: ${inv.invoiceNumber}   |   Order: ${inv.orderCode}`,
          `Date: ${inv.invoiceDate}   |   Status: ${inv.invoiceStatus}`,
          `Shop: ${inv.retailerBusinessName}`,
          `Items:`,
          ...inv.items.map(
            (it) =>
              `  - ${it.productName} (${it.packSize}) x${it.quantity} = Rs. ${it.lineTotal.toFixed(2)}`
          ),
          `Subtotal: Rs. ${inv.subtotal.toFixed(2)} | Delivery: Rs. ${inv.deliveryCharge.toFixed(2)} | Total: Rs. ${inv.totalPayable.toFixed(2)}`,
          `Paid to Date: Rs. ${(inv.amountReceived ?? 0).toFixed(2)} | Balance Due: Rs. ${(inv.balanceDue ?? 0).toFixed(2)}`,
          `Exempt from GST (Pure Agricultural Dairy Produce)`,
        ].join("\n")
      )
      .join("\n\n");

    downloadTextFile(
      `yog_milk_invoices_${new Date().toISOString().slice(0, 10)}.txt`,
      content || "No invoices match current filters."
    );
    showToast(`Downloaded summary for ${invoices.length} Non-GST invoices.`);
  };

  return (
    <div className="space-y-6 pb-12 animate-in fade-in duration-300">
      {/* Toast */}
      {toastMessage && (
        <div className="fixed bottom-6 right-6 z-50 flex items-center gap-2.5 px-4 py-3 rounded-xl bg-primary text-white shadow-xl text-xs font-semibold animate-in slide-in-from-bottom-5">
          <CheckCircle2 className="h-4 w-4 text-emerald-400 shrink-0" />
          <span>{toastMessage}</span>
        </div>
      )}

      {/* Page Heading */}
      <div className="flex flex-col md:flex-row md:items-end justify-between gap-4 pb-3 border-b border-dairy-subtle">
        <div>
          <div className="flex items-center gap-2 text-xs text-muted-foreground mb-1">
            <span>Billing Operations</span>
            <span>/</span>
            <span className="text-primary font-semibold">
              Commercial Invoices
            </span>
          </div>
          <div className="flex items-center gap-3">
            <h1 className="font-serif text-2xl md:text-3xl font-bold text-primary tracking-tight">
              Bills &amp; Invoices (Non-GST)
            </h1>
            <span className="px-2.5 py-0.5 rounded-full text-xs font-bold bg-emerald-50 text-emerald-800 border border-emerald-200">
              Non-GST Farm Bills
            </span>
          </div>
          <p className="text-xs text-muted-foreground mt-0.5">
            Historical non-GST commercial invoices backed by Supabase &amp; private PDF storage.
          </p>
        </div>

        <div className="flex items-center flex-wrap gap-2.5 shrink-0">
          <button
            type="button"
            onClick={() => void loadInvoices({ silent: true })}
            disabled={isRefreshing}
            className="flex items-center gap-2 px-3 py-2 rounded-xl border border-dairy-subtle bg-white hover:bg-dairy-surface-low text-dairy-dark text-xs font-semibold shadow-2xs transition-colors disabled:opacity-50"
          >
            <RefreshCw
              className={cn(
                "h-4 w-4 text-muted-foreground",
                isRefreshing && "animate-spin"
              )}
            />
            <span>Refresh</span>
          </button>

          <button
            type="button"
            onClick={downloadSummaryBatch}
            disabled={invoices.length === 0}
            className="flex items-center gap-2 px-3.5 py-2 rounded-xl border border-dairy-subtle bg-white hover:bg-dairy-surface-low text-dairy-dark text-xs font-semibold shadow-2xs transition-colors disabled:opacity-50"
          >
            <Download className="h-4 w-4 text-muted-foreground" />
            <span>Export Batch</span>
          </button>

          {canManageInvoices ? (
            <button
              type="button"
              onClick={() => void handleOpenGenerateModal()}
              className="flex items-center gap-2 px-4 py-2 rounded-xl bg-primary text-white hover:bg-primary-container text-xs font-bold shadow-md transition-all active:scale-95"
            >
              <FilePlus2 className="h-4 w-4" />
              <span>+ Generate Invoice</span>
            </button>
          ) : (
            <span className="inline-flex items-center gap-1.5 px-3 py-2 rounded-xl bg-dairy-surface-low border border-dairy-subtle text-[11px] font-semibold text-muted-foreground">
              <Lock className="h-3.5 w-3.5" />
              Read-only ({role ?? "Staff"})
            </span>
          )}
        </div>
      </div>

      {/* Rule 4.5 Non-GST Policy Banner */}
      <div className="p-4 rounded-xl border border-primary/20 bg-primary/5 flex items-start gap-3 shadow-2xs">
        <ShieldCheck className="h-5 w-5 text-primary shrink-0 mt-0.5" />
        <div className="text-xs text-dairy-dark leading-relaxed">
          <p className="font-bold">Non-GST Farm Billing Notice</p>
          <p className="text-muted-foreground mt-0.5">
            YOG MILK is not GST registered and sells pure agricultural dairy produce. Bills are titled{" "}
            <strong>&ldquo;Commercial Invoice / Delivery Memo&rdquo;</strong> with historical order-item pricing, FSSAI details
            {stats.fssaiNumber ? ` (${stats.fssaiNumber})` : ""}, and live collection tracking. Zero GSTIN, HSN, or tax lines are added.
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
            onClick={() => void loadInvoices()}
            className="px-3 py-1.5 rounded-lg bg-red-600 text-white font-bold hover:bg-red-700 transition-colors shrink-0"
          >
            Retry
          </button>
        </div>
      )}

      {/* KPI Overview Strip */}
      {isLoading ? (
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3.5">
          {[0, 1, 2, 3].map((i) => (
            <div
              key={i}
              className="h-24 rounded-xl bg-white border border-dairy-subtle p-4 animate-pulse space-y-2.5"
            >
              <div className="h-3 w-28 bg-dairy-surface rounded" />
              <div className="h-6 w-32 bg-dairy-surface rounded" />
              <div className="h-3 w-40 bg-dairy-surface rounded" />
            </div>
          ))}
        </div>
      ) : (
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3.5">
          <div className="p-4 rounded-xl bg-white border border-dairy-subtle shadow-xs">
            <div className="text-[11px] font-bold uppercase tracking-wider text-muted-foreground mb-1">
              Total Invoiced Value
            </div>
            <div className="text-xl font-bold font-mono text-primary">
              ₹{stats.totalInvoicedAmount.toFixed(2)}
            </div>
            <p className="text-[11px] text-muted-foreground mt-0.5">
              {stats.totalInvoices} total · {stats.thisMonthCount} this month (IST)
            </p>
          </div>

          <div className="p-4 rounded-xl bg-white border border-dairy-subtle shadow-xs">
            <div className="text-[11px] font-bold uppercase tracking-wider text-muted-foreground mb-1">
              Collected Against Invoices
            </div>
            <div className="text-xl font-bold font-mono text-emerald-800">
              ₹{stats.totalCollectedAmount.toFixed(2)}
            </div>
            <p className="text-[11px] text-emerald-700 mt-0.5">
              {stats.paidCount} fully paid invoices
            </p>
          </div>

          <div className="p-4 rounded-xl bg-amber-50/70 border border-amber-200/80 shadow-xs">
            <div className="text-[11px] font-bold uppercase tracking-wider text-amber-900 mb-1">
              Outstanding Balance
            </div>
            <div className="text-xl font-bold font-mono text-amber-800">
              ₹{stats.totalBalanceDue.toFixed(2)}
            </div>
            <p className="text-[11px] text-amber-900 mt-0.5">
              {stats.issuedCount} issued · {stats.voidedCount} voided
            </p>
          </div>

          <div className="p-4 rounded-xl bg-white border border-dairy-subtle shadow-xs">
            <div className="text-[11px] font-bold uppercase tracking-wider text-muted-foreground mb-1">
              FSSAI Registration
            </div>
            <div className="text-sm font-mono font-bold text-emerald-800">
              {stats.fssaiNumber || "Not Configured"}
            </div>
            <p className="text-[11px] text-muted-foreground mt-0.5 truncate">
              {stats.hubAddress || "Configure hub address in Settings"}
            </p>
          </div>
        </div>
      )}

      {/* Main Invoices Table Card */}
      <div className="bg-white rounded-2xl border border-dairy-subtle shadow-xs overflow-hidden">
        {/* Toolbar */}
        <div className="p-4 sm:px-6 sm:py-4 border-b border-dairy-subtle flex flex-col xl:flex-row xl:items-center justify-between gap-4 bg-white">
          <div className="flex items-center gap-2 flex-wrap">
            {[
              { id: "all", label: "All Invoices", count: stats.totalInvoices },
              { id: "PAID", label: "Paid", count: stats.paidCount },
              { id: "ISSUED", label: "Issued / Due", count: stats.issuedCount },
              { id: "VOIDED", label: "Voided", count: stats.voidedCount },
            ].map((tab) => {
              const isActive = statusTab === tab.id;
              return (
                <button
                  key={tab.id}
                  type="button"
                  onClick={() => setStatusTab(tab.id as InvoiceStatusFilter)}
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
            <div className="relative w-full sm:w-56">
              <Search className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
              <input
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Search invoice #, order, shop..."
                className="w-full pl-9 pr-3 py-1.5 text-xs rounded-xl border border-dairy-subtle bg-dairy-surface-low/50 text-dairy-dark placeholder:text-muted-foreground focus:outline-none focus:ring-1 focus:ring-primary"
              />
            </div>

            <select
              value={retailerFilter}
              onChange={(e) => setRetailerFilter(e.target.value)}
              className="bg-dairy-surface-low/50 border border-dairy-subtle rounded-xl text-xs py-1.5 px-3 text-dairy-dark focus:outline-none focus:ring-1 focus:ring-primary max-w-[180px]"
            >
              <option value="all">All Retailers</option>
              {retailerOptions.map((r) => (
                <option key={r.id} value={r.id}>
                  {r.businessName}
                </option>
              ))}
            </select>

            <select
              value={dateFilter}
              onChange={(e) =>
                setDateFilter(e.target.value as InvoiceDateFilter)
              }
              className="bg-dairy-surface-low/50 border border-dairy-subtle rounded-xl text-xs py-1.5 px-3 text-dairy-dark focus:outline-none focus:ring-1 focus:ring-primary"
            >
              <option value="all">All Dates</option>
              <option value="today">Today (IST)</option>
              <option value="yesterday">Yesterday (IST)</option>
              <option value="this_month">This Month</option>
            </select>

            <select
              value={sortOrder}
              onChange={(e) => setSortOrder(e.target.value as InvoiceSortOrder)}
              className="bg-dairy-surface-low/50 border border-dairy-subtle rounded-xl text-xs py-1.5 px-3 text-dairy-dark focus:outline-none focus:ring-1 focus:ring-primary"
            >
              <option value="newest">Newest First</option>
              <option value="oldest">Oldest First</option>
              <option value="amount_desc">Highest Amount</option>
              <option value="amount_asc">Lowest Amount</option>
            </select>
          </div>
        </div>

        {/* Invoices Table */}
        <div className="overflow-x-auto">
          <table className="w-full text-left border-collapse text-xs">
            <thead>
              <tr className="bg-dairy-surface-low text-muted-foreground uppercase text-[10px] font-bold tracking-wider border-b border-dairy-subtle">
                <th className="py-3 px-6">Invoice # &amp; Date</th>
                <th className="py-3 px-4">Order Reference</th>
                <th className="py-3 px-4">Retailer Outlet</th>
                <th className="py-3 px-4 text-right">Invoice Total</th>
                <th className="py-3 px-4 text-right">Paid / Due</th>
                <th className="py-3 px-4">Invoice Status</th>
                <th className="py-3 px-4">PDF Vault</th>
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
              ) : invoices.length === 0 ? (
                <tr>
                  <td
                    colSpan={8}
                    className="py-12 text-center text-muted-foreground"
                  >
                    <FileText className="h-10 w-10 text-muted-foreground/40 mx-auto mb-2" />
                    <p className="font-semibold text-dairy-dark text-sm">
                      No invoices found
                    </p>
                    <p className="text-xs text-muted-foreground mt-0.5">
                      Adjust your search terms or filter selection.
                    </p>
                  </td>
                </tr>
              ) : (
                invoices.map((inv) => (
                  <tr
                    key={inv.id}
                    onClick={() => void handleOpenPreview(inv)}
                    className={cn(
                      "hover:bg-dairy-surface-low/60 transition-colors cursor-pointer group",
                      inv.invoiceStatus === "VOIDED" && "bg-zinc-50 opacity-70"
                    )}
                  >
                    <td className="py-3.5 px-6">
                      <div className="font-mono font-bold text-primary group-hover:underline">
                        {inv.invoiceNumber}
                      </div>
                      <div className="text-[11px] text-muted-foreground">
                        {inv.invoiceDate}
                      </div>
                    </td>

                    <td className="py-3.5 px-4 font-mono font-bold text-secondary">
                      {inv.orderCode}
                    </td>

                    <td className="py-3.5 px-4">
                      <div className="font-bold text-dairy-dark">
                        {inv.retailerBusinessName}
                      </div>
                      <div className="text-[11px] text-muted-foreground">
                        {inv.retailerOwnerName || "Owner"} · {inv.retailerArea}
                      </div>
                    </td>

                    <td className="py-3.5 px-4 text-right font-mono font-bold text-dairy-dark">
                      ₹{inv.totalPayable.toFixed(2)}
                    </td>

                    <td className="py-3.5 px-4 text-right font-mono">
                      <div className="text-emerald-800 font-semibold">
                        ₹{(inv.amountReceived ?? 0).toFixed(2)}
                      </div>
                      {(inv.balanceDue ?? 0) > 0 && (
                        <div className="text-[10px] text-amber-800">
                          Due: ₹{(inv.balanceDue ?? 0).toFixed(2)}
                        </div>
                      )}
                    </td>

                    <td className="py-3.5 px-4">
                      <span
                        className={cn(
                          "inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[10px] font-bold",
                          inv.invoiceStatus === "PAID" &&
                            "bg-emerald-100 text-emerald-800",
                          inv.invoiceStatus === "ISSUED" &&
                            "bg-amber-100 text-amber-800",
                          inv.invoiceStatus === "VOIDED" &&
                            "bg-red-100 text-red-800 line-through"
                        )}
                      >
                        ● {inv.invoiceStatus} ({inv.paymentMethod})
                      </span>
                    </td>

                    <td className="py-3.5 px-4">
                      {inv.pdfStoragePath ? (
                        <span className="px-2 py-0.5 rounded bg-emerald-50 text-emerald-800 border border-emerald-200 text-[10px] font-bold">
                          Archived
                        </span>
                      ) : (
                        <span className="px-2 py-0.5 rounded bg-dairy-surface text-muted-foreground text-[10px]">
                          On-demand
                        </span>
                      )}
                    </td>

                    <td
                      className="py-3.5 px-6 text-right"
                      onClick={(e) => e.stopPropagation()}
                    >
                      <button
                        type="button"
                        onClick={() => void handleOpenPreview(inv)}
                        className="px-2.5 py-1 rounded-lg bg-primary/10 hover:bg-primary/20 text-primary font-bold text-[11px] transition-colors"
                      >
                        Preview &amp; PDF
                      </button>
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
            Showing <strong className="text-dairy-dark">{invoices.length}</strong>{" "}
            of <strong className="text-dairy-dark">{totalCount}</strong> commercial
            non-GST invoices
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

      {/* Invoice Preview Modal */}
      {selectedInvoice && (
        <InvoicePreviewModal
          invoice={selectedInvoice}
          transactions={selectedTransactions}
          adminName={user.name || "Authorized Admin"}
          canManageInvoices={canManageInvoices}
          isLoadingDetail={isLoadingDetail}
          isOpen={!!selectedInvoice}
          onClose={() => {
            setSelectedInvoice(null);
            setSelectedTransactions([]);
          }}
          onArchivePdf={handleArchivePdf}
          onOpenSignedPdf={handleOpenSignedPdf}
        />
      )}

      {/* Generate Invoice Modal */}
      <GenerateInvoiceModal
        isOpen={isGenerateOpen}
        eligibleOrders={eligibleOrders}
        isLoadingOrders={isLoadingEligible}
        onClose={() => setIsGenerateOpen(false)}
        onGenerate={handleGenerateInvoice}
      />
    </div>
  );
}
