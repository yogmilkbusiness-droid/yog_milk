"use client";

import { useCallback, useEffect, useMemo, useState } from "react";
import { useParams } from "next/navigation";
import Link from "next/link";
import {
  ChevronLeft,
  Phone,
  Mail,
  MapPin,
  Truck,
  Clock,
  CheckCircle2,
  AlertCircle,
  FileText,
  IndianRupee,
  ShoppingCart,
  Download,
  Edit3,
  PauseCircle,
  PlayCircle,
  Lock,
  PlusCircle,
  History,
  BarChart3,
  Building2,
  AlertTriangle,
  RefreshCw,
  ChevronRight,
  Store,
  Eye,
  XCircle,
} from "lucide-react";
import { Badge } from "@/components/ui/badge";
import {
  LiveRetailerDeliverySummary,
  LiveRetailerDetail,
  LiveRetailerInvoiceSummary,
  LiveRetailerOrderSummary,
  LiveRetailerPaymentSummary,
  RetailerApprovalStatus,
  RetailerDocument,
  RetailerScopedPage,
} from "@/lib/contracts/retailer";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import {
  RetailersError,
  SupabaseRetailersRepository,
} from "@/lib/repositories/retailers-repository";
import { RetailersService } from "@/lib/services/retailers-service";
import { RetailerApprovalModal } from "@/components/features/retailers/RetailerApprovalModal";
import {
  RetailerConfirmActionModal,
  SensitiveActionType,
} from "@/components/features/retailers/RetailerConfirmActionModal";
import {
  RetailerEditFormPayload,
  RetailerEditModal,
} from "@/components/features/retailers/RetailerEditModal";
import {
  DocumentModalMode,
  RetailerDocumentModal,
} from "@/components/features/retailers/RetailerDocumentModal";
import { useAdminAuth } from "@/components/auth/AuthContext";
import { formatCurrency, cn } from "@/lib/utils";

type ActiveTab =
  | "overview"
  | "orders"
  | "payments"
  | "invoices"
  | "deliveries"
  | "analytics"
  | "timeline";

type PageState = "loading" | "ready" | "not_found" | "error";

interface ScopedTabState<T> {
  data: RetailerScopedPage<T>;
  isLoading: boolean;
  error: string | null;
}

const TAB_PAGE_SIZE = 10;

function createEmptyTabState<T>(): ScopedTabState<T> {
  return {
    data: { items: [], totalCount: 0, page: 1, pageSize: TAB_PAGE_SIZE },
    isLoading: false,
    error: null,
  };
}

function formatDateTime(iso: string | null | undefined): string {
  if (!iso) return "—";
  const parsed = new Date(iso);
  if (Number.isNaN(parsed.getTime())) return iso;
  return parsed.toLocaleString("en-IN", {
    day: "2-digit",
    month: "short",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
    hour12: true,
  });
}

function formatDateOnly(iso: string | null | undefined): string {
  if (!iso) return "—";
  const parsed = new Date(iso);
  if (Number.isNaN(parsed.getTime())) return iso;
  return parsed.toLocaleDateString("en-IN", {
    day: "2-digit",
    month: "short",
    year: "numeric",
  });
}

function getOrderBadgeVariant(
  status: string
): "placed" | "confirmed" | "processing" | "ready" | "outForDelivery" | "delivered" {
  switch (status) {
    case "CONFIRMED":
      return "confirmed";
    case "PROCESSING":
      return "processing";
    case "READY_FOR_DELIVERY":
      return "ready";
    case "OUT_FOR_DELIVERY":
      return "outForDelivery";
    case "DELIVERED":
      return "delivered";
    default:
      return "placed";
  }
}

function getDocumentBadgeVariant(
  status: string
): "delivered" | "pending" | "outline" {
  if (status === "VERIFIED") return "delivered";
  if (status === "PENDING_REVIEW") return "pending";
  return "outline";
}

function TabPagination({
  page,
  pageSize,
  totalCount,
  isLoading,
  onPageChange,
}: {
  page: number;
  pageSize: number;
  totalCount: number;
  isLoading: boolean;
  onPageChange: (nextPage: number) => void;
}) {
  const totalPages = Math.max(1, Math.ceil(totalCount / pageSize));
  if (totalCount <= pageSize) return null;

  return (
    <div className="px-4 py-3 border-t border-dairy-subtle bg-dairy-surface-low/50 flex items-center justify-between text-xs">
      <span className="text-muted-foreground">
        Page <strong className="text-dairy-dark">{page}</strong> of{" "}
        <strong className="text-dairy-dark">{totalPages}</strong> ({totalCount}{" "}
        total)
      </span>
      <div className="flex items-center gap-2">
        <button
          type="button"
          disabled={isLoading || page <= 1}
          onClick={() => onPageChange(page - 1)}
          className="px-2.5 py-1 rounded-lg border border-dairy-subtle bg-white text-dairy-dark font-semibold hover:bg-dairy-surface-low disabled:opacity-40"
        >
          Previous
        </button>
        <button
          type="button"
          disabled={isLoading || page >= totalPages}
          onClick={() => onPageChange(page + 1)}
          className="px-2.5 py-1 rounded-lg border border-dairy-subtle bg-white text-dairy-dark font-semibold hover:bg-dairy-surface-low disabled:opacity-40 inline-flex items-center gap-1"
        >
          <span>Next</span>
          <ChevronRight className="h-3.5 w-3.5" />
        </button>
      </div>
    </div>
  );
}

export default function Retailer360Page() {
  const params = useParams();
  const { permissions } = useAdminAuth();
  const retailerId = typeof params?.id === "string" ? params.id : "";

  const retailersService = useMemo(
    () =>
      new RetailersService(
        new SupabaseRetailersRepository(createSupabaseBrowserClient())
      ),
    []
  );

  const [pageState, setPageState] = useState<PageState>("loading");
  const [loadError, setLoadError] = useState<string | null>(null);
  const [retailer, setRetailer] = useState<LiveRetailerDetail | null>(null);
  const [isRefreshing, setIsRefreshing] = useState(false);

  const [ordersTab, setOrdersTab] = useState<
    ScopedTabState<LiveRetailerOrderSummary>
  >(() => createEmptyTabState());
  const [paymentsTab, setPaymentsTab] = useState<
    ScopedTabState<LiveRetailerPaymentSummary>
  >(() => createEmptyTabState());
  const [invoicesTab, setInvoicesTab] = useState<
    ScopedTabState<LiveRetailerInvoiceSummary>
  >(() => createEmptyTabState());
  const [deliveriesTab, setDeliveriesTab] = useState<
    ScopedTabState<LiveRetailerDeliverySummary>
  >(() => createEmptyTabState());

  const [activeTab, setActiveTab] = useState<ActiveTab>("overview");

  // Modals
  const [isApprovalOpen, setIsApprovalOpen] = useState(false);
  const [isEditOpen, setIsEditOpen] = useState(false);
  const [actionTarget, setActionTarget] = useState<SensitiveActionType | null>(
    null
  );
  const [actionError, setActionError] = useState<string | null>(null);
  const [actionSuccess, setActionSuccess] = useState<string | null>(null);
  const [selectedDocument, setSelectedDocument] = useState<{
    doc: RetailerDocument;
    mode: DocumentModalMode;
  } | null>(null);

  const loadOrdersPage = useCallback(
    async (id: string, page: number) => {
      setOrdersTab((prev) => ({ ...prev, isLoading: true, error: null }));
      try {
        const data = await retailersService.listRetailerOrders(
          id,
          page,
          TAB_PAGE_SIZE
        );
        setOrdersTab({ data, isLoading: false, error: null });
      } catch (err) {
        setOrdersTab((prev) => ({
          ...prev,
          isLoading: false,
          error:
            err instanceof Error
              ? err.message
              : "Failed to load retailer orders.",
        }));
      }
    },
    [retailersService]
  );

  const loadPaymentsPage = useCallback(
    async (id: string, page: number) => {
      setPaymentsTab((prev) => ({ ...prev, isLoading: true, error: null }));
      try {
        const data = await retailersService.listRetailerPayments(
          id,
          page,
          TAB_PAGE_SIZE
        );
        setPaymentsTab({ data, isLoading: false, error: null });
      } catch (err) {
        setPaymentsTab((prev) => ({
          ...prev,
          isLoading: false,
          error:
            err instanceof Error
              ? err.message
              : "Failed to load retailer payments.",
        }));
      }
    },
    [retailersService]
  );

  const loadInvoicesPage = useCallback(
    async (id: string, page: number) => {
      setInvoicesTab((prev) => ({ ...prev, isLoading: true, error: null }));
      try {
        const data = await retailersService.listRetailerInvoices(
          id,
          page,
          TAB_PAGE_SIZE
        );
        setInvoicesTab({ data, isLoading: false, error: null });
      } catch (err) {
        setInvoicesTab((prev) => ({
          ...prev,
          isLoading: false,
          error:
            err instanceof Error
              ? err.message
              : "Failed to load retailer invoices.",
        }));
      }
    },
    [retailersService]
  );

  const loadDeliveriesPage = useCallback(
    async (id: string, page: number) => {
      setDeliveriesTab((prev) => ({ ...prev, isLoading: true, error: null }));
      try {
        const data = await retailersService.listRetailerDeliveries(
          id,
          page,
          TAB_PAGE_SIZE
        );
        setDeliveriesTab({ data, isLoading: false, error: null });
      } catch (err) {
        setDeliveriesTab((prev) => ({
          ...prev,
          isLoading: false,
          error:
            err instanceof Error
              ? err.message
              : "Failed to load retailer deliveries.",
        }));
      }
    },
    [retailersService]
  );

  const loadRetailerProfile = useCallback(
    async (backgroundRefresh = false) => {
      if (!retailerId) {
        setRetailer(null);
        setPageState("not_found");
        return;
      }

      if (backgroundRefresh) {
        setIsRefreshing(true);
      } else {
        setPageState("loading");
      }
      setLoadError(null);

      try {
        const detail = await retailersService.getRetailerDetail(retailerId);
        if (!detail) {
          setRetailer(null);
          setPageState("not_found");
          return;
        }

        setRetailer(detail);
        setPageState("ready");

        await Promise.all([
          loadOrdersPage(detail.id, 1),
          loadPaymentsPage(detail.id, 1),
          loadInvoicesPage(detail.id, 1),
          loadDeliveriesPage(detail.id, 1),
        ]);
      } catch (err) {
        if (err instanceof RetailersError && err.code === "VALIDATION_ERROR") {
          setRetailer(null);
          setPageState("not_found");
          return;
        }
        setLoadError(
          err instanceof Error
            ? err.message
            : "Unable to load retailer profile."
        );
        if (!backgroundRefresh) {
          setPageState("error");
        }
      } finally {
        setIsRefreshing(false);
      }
    },
    [
      retailerId,
      retailersService,
      loadOrdersPage,
      loadPaymentsPage,
      loadInvoicesPage,
      loadDeliveriesPage,
    ]
  );

  useEffect(() => {
    void loadRetailerProfile(false);
  }, [loadRetailerProfile]);

  const handleApprove = async (slot: string) => {
    if (!retailer) return;
    if (slot && slot !== retailer.deliverySlot) {
      await retailersService.updateInfo(retailer.id, { deliverySlot: slot });
    }
    const updated = await retailersService.updateStatus(
      retailer.id,
      "APPROVED",
      `Shop approved for morning delivery (${slot})`
    );
    setRetailer(updated);
  };

  const handleSensitiveAction = async (reason: string) => {
    if (!retailer || !actionTarget) return;
    setActionError(null);

    let newStatus: RetailerApprovalStatus = "APPROVED";
    if (actionTarget === "SUSPEND") newStatus = "SUSPENDED";
    else if (actionTarget === "DEACTIVATE") newStatus = "DEACTIVATED";
    else if (actionTarget === "REJECT") newStatus = "REJECTED";
    else if (actionTarget === "ACTIVATE") newStatus = "APPROVED";

    try {
      const updated = await retailersService.updateStatus(
        retailer.id,
        newStatus,
        reason ||
          (newStatus === "APPROVED"
            ? "Account activated by administrator"
            : undefined)
      );
      setRetailer(updated);
      setActionTarget(null);
    } catch (err) {
      const message =
        err instanceof Error ? err.message : "Failed to update retailer status.";
      setActionError(message);
      throw err;
    }
  };

  const handleSaveInfo = async (updates: RetailerEditFormPayload) => {
    if (!retailer) return;
    setActionSuccess(null);
    const updated = await retailersService.updateInfo(retailer.id, updates);
    setRetailer(updated);
    setActionSuccess("Retailer profile updated successfully.");
  };

  const handleGetDocumentSignedUrl = useCallback(
    async (storagePath: string): Promise<string> => {
      if (!retailer) {
        throw new Error("Retailer context is unavailable.");
      }
      const belongsToRetailer = retailer.documents.some(
        (d) => d.storagePath === storagePath
      );
      if (!belongsToRetailer) {
        throw new Error(
          "Document path does not belong to the selected retailer."
        );
      }
      return retailersService.getDocumentUrl(storagePath);
    },
    [retailer, retailersService]
  );

  const handleVerifyDocument = useCallback(
    async (
      documentId: string,
      status: "VERIFIED" | "REJECTED",
      notes?: string
    ) => {
      if (!retailer) return;
      const belongsToRetailer = retailer.documents.some(
        (d) => d.id === documentId
      );
      if (!belongsToRetailer) {
        throw new Error("Document does not belong to the selected retailer.");
      }
      await retailersService.verifyDocument(documentId, status, notes);
      await loadRetailerProfile(true);
    },
    [retailer, retailersService, loadRetailerProfile]
  );

  if (pageState === "loading") {
    return (
      <div className="space-y-6 animate-pulse">
        <div className="flex items-center justify-between">
          <div className="h-4 w-56 rounded bg-dairy-surface-high" />
          <div className="h-4 w-36 rounded bg-dairy-surface-high" />
        </div>
        <div className="bg-white rounded-2xl p-6 border border-dairy-subtle space-y-4">
          <div className="flex items-center gap-4">
            <div className="w-16 h-16 rounded-2xl bg-dairy-surface-high" />
            <div className="space-y-2 flex-1">
              <div className="h-6 w-64 rounded bg-dairy-surface-high" />
              <div className="h-4 w-48 rounded bg-dairy-surface-low" />
            </div>
          </div>
          <div className="h-4 w-full max-w-xl rounded bg-dairy-surface-low" />
        </div>
        <div className="grid grid-cols-2 md:grid-cols-4 xl:grid-cols-8 gap-3">
          {Array.from({ length: 8 }).map((_, idx) => (
            <div
              key={idx}
              className="bg-white p-3.5 rounded-xl border border-dairy-subtle h-24"
            >
              <div className="h-3 w-16 rounded bg-dairy-surface-low" />
              <div className="h-6 w-20 rounded bg-dairy-surface-high mt-3" />
            </div>
          ))}
        </div>
        <div className="bg-white rounded-2xl p-6 border border-dairy-subtle h-64" />
      </div>
    );
  }

  if (pageState === "not_found") {
    return (
      <div className="bg-white rounded-2xl p-10 border border-dairy-subtle shadow-xs text-center max-w-lg mx-auto my-8 space-y-4">
        <div className="w-12 h-12 rounded-2xl bg-dairy-surface-low border border-dairy-subtle flex items-center justify-center mx-auto text-primary">
          <Store className="h-6 w-6" />
        </div>
        <div className="space-y-1">
          <h1 className="font-serif text-xl font-bold text-primary">
            Retailer Not Found
          </h1>
          <p className="text-xs text-muted-foreground">
            The requested retailer ID does not exist or is not a valid retailer
            record.
          </p>
        </div>
        <Link
          href="/retailers"
          className="inline-flex items-center gap-1.5 px-4 py-2 rounded-xl bg-primary hover:bg-primary-container text-white text-xs font-bold shadow-xs transition-colors"
        >
          <ChevronLeft className="h-4 w-4" />
          <span>Back to Retailers List</span>
        </Link>
      </div>
    );
  }

  if (pageState === "error" || !retailer) {
    return (
      <div className="bg-white rounded-2xl p-10 border border-rose-200 shadow-xs text-center max-w-lg mx-auto my-8 space-y-4">
        <div className="w-12 h-12 rounded-2xl bg-rose-50 border border-rose-200 flex items-center justify-center mx-auto text-rose-700">
          <AlertCircle className="h-6 w-6" />
        </div>
        <div className="space-y-1">
          <h1 className="font-serif text-xl font-bold text-rose-900">
            Unable to Load Retailer Profile
          </h1>
          <p className="text-xs text-rose-700">
            {loadError || "A database or network error occurred."}
          </p>
        </div>
        <div className="flex items-center justify-center gap-3">
          <button
            type="button"
            onClick={() => void loadRetailerProfile(false)}
            className="inline-flex items-center gap-1.5 px-4 py-2 rounded-xl bg-primary hover:bg-primary-container text-white text-xs font-bold shadow-xs transition-colors"
          >
            <RefreshCw className="h-3.5 w-3.5" />
            <span>Retry</span>
          </button>
          <Link
            href="/retailers"
            className="inline-flex items-center gap-1.5 px-4 py-2 rounded-xl border border-dairy-subtle text-xs font-bold text-dairy-dark hover:bg-dairy-surface-low transition-colors"
          >
            <ChevronLeft className="h-4 w-4" />
            <span>Back to Retailers</span>
          </Link>
        </div>
      </div>
    );
  }

  const totalBilled = Number(retailer.totalBilledValue) || 0;
  const totalPaymentsReceived = Number(retailer.totalPaymentsReceived) || 0;
  const outstandingBalance = Number(retailer.outstandingBalance) || 0;

  const initials = retailer.ownerName
    .split(" ")
    .filter(Boolean)
    .map((n) => n[0])
    .join("")
    .slice(0, 2)
    .toUpperCase();

  const isBlocked = retailer.approvalStatus === "BLOCKED";
  const isPending = retailer.approvalStatus === "WAITING_APPROVAL";
  const isSuspended = retailer.approvalStatus === "SUSPENDED";
  const isRejected = retailer.approvalStatus === "REJECTED";
  const isDeactivated = retailer.approvalStatus === "DEACTIVATED";
  const isApproved = retailer.approvalStatus === "APPROVED";

  const liveSettlementPercent =
    totalBilled > 0
      ? Math.min(100, Math.round((totalPaymentsReceived / totalBilled) * 1000) / 10)
      : 100;

  const latestOrder = ordersTab.data.items[0];
  const latestPayment =
    paymentsTab.data.items.find((p) => p.paymentStatus === "PAID") ??
    paymentsTab.data.items[0];
  const latestDelivery = deliveriesTab.data.items[0];

  return (
    <div className="space-y-6">
      {/* Top Breadcrumb Navigation */}
      <div className="flex flex-wrap items-center justify-between gap-2 pb-1">
        <div className="flex items-center gap-2 text-xs text-muted-foreground">
          <Link
            href="/retailers"
            className="flex items-center gap-1 hover:text-primary transition-colors font-medium"
          >
            <ChevronLeft className="h-4 w-4" />
            <span>Back to Retailers List</span>
          </Link>
          <span>/</span>
          <span className="font-semibold text-dairy-dark">
            {retailer.businessName} ({retailer.accountCode})
          </span>
        </div>

        <div className="flex items-center gap-3">
          <span className="text-[11px] font-mono text-muted-foreground">
            Registered: {formatDateOnly(retailer.registeredAt)}
          </span>
          <button
            type="button"
            disabled={isRefreshing}
            onClick={() => void loadRetailerProfile(true)}
            className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg border border-dairy-subtle bg-white text-xs font-semibold text-primary hover:bg-dairy-surface-low disabled:opacity-50"
          >
            <RefreshCw
              className={cn("h-3.5 w-3.5", isRefreshing && "animate-spin")}
            />
            <span>Refresh</span>
          </button>
        </div>
      </div>

      {actionSuccess && (
        <div className="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-3 text-xs text-emerald-900 flex items-center justify-between gap-3">
          <div className="flex items-center gap-2">
            <CheckCircle2 className="h-4 w-4 text-emerald-600 shrink-0" />
            <span>{actionSuccess}</span>
          </div>
          <button
            type="button"
            onClick={() => setActionSuccess(null)}
            className="font-bold underline shrink-0"
          >
            Dismiss
          </button>
        </div>
      )}

      {loadError && (
        <div className="rounded-xl border border-rose-200 bg-rose-50 px-4 py-3 text-xs text-rose-800 flex items-center justify-between gap-3">
          <div className="flex items-center gap-2">
            <AlertCircle className="h-4 w-4 text-rose-600 shrink-0" />
            <span>{loadError}</span>
          </div>
          <button
            type="button"
            onClick={() => void loadRetailerProfile(true)}
            className="font-bold underline shrink-0"
          >
            Retry
          </button>
        </div>
      )}

      {/* ========================================================================= */}
      {/* 1. CUSTOMER 360 HEADER BANNER (Editorial Card Tier 1)                     */}
      {/* ========================================================================= */}
      <section className="bg-white rounded-2xl p-6 border border-dairy-subtle shadow-xs space-y-5">
        <div className="flex flex-col lg:flex-row items-start lg:items-center justify-between gap-6 pb-4 border-b border-dairy-subtle">
          {/* Left Info Cluster */}
          <div className="flex items-start gap-4">
            <div
              className={cn(
                "w-16 h-16 rounded-2xl flex items-center justify-center font-serif text-2xl font-bold shadow-xs shrink-0",
                isBlocked
                  ? "bg-rose-100 text-rose-800"
                  : isPending
                  ? "bg-amber-100 text-amber-900"
                  : isSuspended || isDeactivated
                  ? "bg-dairy-surface-low text-muted-foreground"
                  : "bg-primary text-white"
              )}
            >
              {initials || "YM"}
            </div>

            <div className="space-y-1">
              <div className="flex flex-wrap items-center gap-3">
                <h1 className="font-serif text-2xl lg:text-3xl font-bold text-primary tracking-tight">
                  {retailer.ownerName}
                </h1>
                <span className="text-muted-foreground">•</span>
                <span className="font-serif text-lg font-bold text-dairy-dark">
                  {retailer.businessName}
                </span>

                {isBlocked ? (
                  <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-rose-50 text-rose-800 border border-rose-200 text-xs font-bold">
                    <Lock className="h-3.5 w-3.5 text-rose-600" />
                    Payment Blocked
                  </span>
                ) : isPending ? (
                  <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-amber-50 text-amber-900 border border-amber-300 text-xs font-bold">
                    <Clock className="h-3.5 w-3.5 text-amber-600" />
                    Pending Approval
                  </span>
                ) : isSuspended ? (
                  <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-dairy-surface-low text-muted-foreground border border-dairy-subtle text-xs font-bold">
                    <PauseCircle className="h-3.5 w-3.5" />
                    On Hold
                  </span>
                ) : isRejected ? (
                  <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-rose-50 text-rose-800 border border-rose-200 text-xs font-bold">
                    <AlertCircle className="h-3.5 w-3.5 text-rose-600" />
                    Application Rejected
                  </span>
                ) : isDeactivated ? (
                  <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-dairy-surface-low text-muted-foreground border border-dairy-subtle text-xs font-bold">
                    <PauseCircle className="h-3.5 w-3.5" />
                    Deactivated
                  </span>
                ) : (
                  <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-emerald-50 text-emerald-800 border border-emerald-200 text-xs font-bold">
                    <CheckCircle2 className="h-3.5 w-3.5 text-emerald-600" />
                    Active Shop
                  </span>
                )}
              </div>

              <div className="text-xs text-muted-foreground">
                {retailer.businessType} • Account ID:{" "}
                <span className="font-mono font-bold text-dairy-dark">
                  {retailer.accountCode}
                </span>
                {retailer.verifiedAt && (
                  <span>
                    {" "}
                    • Verified on {formatDateOnly(retailer.verifiedAt)}
                  </span>
                )}
                {retailer.boothNumber && (
                  <span> • Booth #{retailer.boothNumber}</span>
                )}
              </div>
            </div>
          </div>

          {/* Action Controls Group */}
          <div className="flex flex-wrap items-center gap-2.5">
            {permissions?.canManageRetailers && (
              <>
                <button
                  type="button"
                  onClick={() => setIsEditOpen(true)}
                  className="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-xl bg-white text-primary border border-dairy-subtle hover:bg-dairy-surface-low text-xs font-bold shadow-2xs transition-colors"
                >
                  <Edit3 className="h-4 w-4" />
                  <span>Edit Account</span>
                </button>

                {isPending && (
                  <>
                    <button
                      type="button"
                      onClick={() => setIsApprovalOpen(true)}
                      className="inline-flex items-center gap-1.5 px-4 py-2 rounded-xl bg-amber-600 hover:bg-amber-700 text-white text-xs font-bold shadow-xs transition-colors"
                    >
                      <CheckCircle2 className="h-4 w-4" />
                      <span>Approve Shop</span>
                    </button>
                    <button
                      type="button"
                      onClick={() => {
                        setActionError(null);
                        setActionTarget("REJECT");
                      }}
                      className="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-xl text-rose-700 hover:bg-rose-50 border border-rose-200 text-xs font-bold transition-colors"
                    >
                      <AlertCircle className="h-4 w-4" />
                      <span>Reject</span>
                    </button>
                  </>
                )}

                {isApproved && (
                  <button
                    type="button"
                    onClick={() => {
                      setActionError(null);
                      setActionTarget("SUSPEND");
                    }}
                    className="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-xl text-rose-700 hover:bg-rose-50 border border-rose-200 text-xs font-bold transition-colors"
                  >
                    <PauseCircle className="h-4 w-4" />
                    <span>Put on Hold</span>
                  </button>
                )}

                {(isSuspended || isRejected || isDeactivated) && (
                  <button
                    type="button"
                    onClick={() => {
                      setActionError(null);
                      setActionTarget("ACTIVATE");
                    }}
                    className="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-bold shadow-xs transition-colors"
                  >
                    <PlayCircle className="h-4 w-4" />
                    <span>Activate Shop</span>
                  </button>
                )}
              </>
            )}

            {permissions?.canRecordPayments && (
              <Link
                href="/payments"
                className="inline-flex items-center gap-1.5 px-4 py-2 rounded-xl bg-primary hover:bg-primary-container text-white text-xs font-bold shadow-xs transition-colors"
              >
                <IndianRupee className="h-4 w-4 text-secondary-container" />
                <span>Record Payment</span>
              </Link>
            )}
          </div>
        </div>

        {/* Secondary Info Line: Contact, Address, Delivery Slot */}
        <div className="flex flex-wrap items-center gap-y-2 gap-x-5 text-xs text-muted-foreground">
          <div className="flex items-center gap-1.5 text-dairy-dark font-medium">
            <Phone className="h-3.5 w-3.5 text-primary" />
            <span className="font-mono">{retailer.phone}</span>
          </div>

          {retailer.email && (
            <div className="flex items-center gap-1.5">
              <Mail className="h-3.5 w-3.5 text-muted-foreground" />
              <span>{retailer.email}</span>
            </div>
          )}

          <div className="flex items-center gap-1.5">
            <MapPin className="h-3.5 w-3.5 text-muted-foreground" />
            <span>
              {retailer.deliveryAddress} ({retailer.area}, {retailer.city})
            </span>
          </div>

          <div className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full bg-dairy-surface-low text-primary font-semibold text-[11px] border border-dairy-subtle">
            <Truck className="h-3.5 w-3.5 text-secondary" />
            <span>{retailer.deliverySlot}</span>
          </div>
        </div>

        {/* Hold reason notice if present */}
        {retailer.holdReason && !isApproved && (
          <div className="rounded-xl border border-dairy-subtle bg-dairy-surface-low px-4 py-2.5 text-xs text-dairy-dark">
            <span className="font-bold">Status Note: </span>
            <span>{retailer.holdReason}</span>
          </div>
        )}

        {/* Hard Rule 4.4 Alert Banner when Payment Hold is active */}
        {retailer.hasPendingPaymentBlock && (
          <div className="rounded-xl border border-amber-300 bg-amber-50/70 p-4 flex flex-col sm:flex-row sm:items-center justify-between gap-3">
            <div className="flex items-start gap-3">
              <div className="p-2 rounded-lg bg-amber-200/60 text-amber-900 shrink-0 mt-0.5">
                <AlertTriangle className="h-4 w-4" />
              </div>
              <div className="text-xs text-amber-950">
                <p className="font-bold">
                  Rule 4.4 Payment Pending Block Active
                </p>
                <p className="mt-0.5 text-amber-800">
                  Shop has an unpaid balance of{" "}
                  <span className="font-mono font-bold text-amber-950">
                    {formatCurrency(outstandingBalance)}
                  </span>
                  . New orders are paused until this amount is cleared (No
                  Credit Policy).
                </p>
              </div>
            </div>

            {permissions?.canRecordPayments && (
              <div className="flex items-center gap-2 shrink-0">
                <Link
                  href="/payments"
                  className="px-3.5 py-1.5 rounded-lg bg-amber-700 hover:bg-amber-800 text-white text-xs font-bold transition-colors shadow-2xs"
                >
                  Record Cash Collection
                </Link>
              </div>
            )}
          </div>
        )}
      </section>

      {/* ========================================================================= */}
      {/* 2. EXECUTIVE METRICS STRIP (v_retailer_360_summary + live latest records) */}
      {/* ========================================================================= */}
      <section className="grid grid-cols-2 md:grid-cols-4 xl:grid-cols-8 gap-3">
        <div className="bg-white p-3.5 rounded-xl border border-dairy-subtle shadow-xs">
          <div className="text-[10px] uppercase font-bold text-muted-foreground tracking-wider">
            Total Orders
          </div>
          <div className="mt-1 font-serif text-xl font-bold font-mono text-primary">
            {retailer.totalOrdersCount}
          </div>
          <div className="text-[10px] text-muted-foreground mt-0.5">
            {retailer.deliveredOrdersCount} delivered
          </div>
        </div>

        <div className="bg-white p-3.5 rounded-xl border border-dairy-subtle shadow-xs">
          <div className="text-[10px] uppercase font-bold text-muted-foreground tracking-wider">
            Total Billed
          </div>
          <div className="mt-1 font-serif text-xl font-bold font-mono text-primary">
            {formatCurrency(totalBilled)}
          </div>
          <div className="text-[10px] text-muted-foreground mt-0.5">
            Direct farm billing
          </div>
        </div>

        <div className="bg-white p-3.5 rounded-xl border border-dairy-subtle shadow-xs">
          <div className="text-[10px] uppercase font-bold text-muted-foreground tracking-wider">
            Payments Recv
          </div>
          <div className="mt-1 font-serif text-xl font-bold font-mono text-emerald-700">
            {formatCurrency(totalPaymentsReceived)}
          </div>
          <div className="text-[10px] text-emerald-700 mt-0.5 font-semibold">
            {Math.round(liveSettlementPercent)}% settled
          </div>
        </div>

        <div
          className={cn(
            "p-3.5 rounded-xl border shadow-xs",
            outstandingBalance > 0
              ? "bg-amber-50/70 border-amber-300"
              : "bg-white border-dairy-subtle"
          )}
        >
          <div className="text-[10px] uppercase font-bold tracking-wider flex items-center justify-between text-amber-900">
            <span>Pending Amount</span>
            {outstandingBalance > 0 && (
              <AlertCircle className="h-3 w-3 text-amber-600" />
            )}
          </div>
          <div
            className={cn(
              "mt-1 font-serif text-xl font-bold font-mono",
              outstandingBalance > 0 ? "text-amber-800" : "text-emerald-700"
            )}
          >
            {formatCurrency(outstandingBalance)}
          </div>
          <div className="text-[10px] text-muted-foreground mt-0.5">
            {outstandingBalance > 0 ? "Balance due" : "Zero liability"}
          </div>
        </div>

        <div className="bg-white p-3.5 rounded-xl border border-dairy-subtle shadow-xs">
          <div className="text-[10px] uppercase font-bold text-muted-foreground tracking-wider">
            Delivered Drops
          </div>
          <div className="mt-1 font-serif text-xl font-bold font-mono text-primary">
            {retailer.deliveredOrdersCount}
          </div>
          <div className="text-[10px] text-muted-foreground mt-0.5">
            Completed orders
          </div>
        </div>

        <div className="bg-white p-3.5 rounded-xl border border-dairy-subtle shadow-xs">
          <div className="text-[10px] uppercase font-bold text-muted-foreground tracking-wider">
            Last Order
          </div>
          <div className="mt-1 font-mono text-xs font-bold text-primary truncate">
            {latestOrder ? latestOrder.orderCode : "None"}
          </div>
          <div className="text-[10px] text-muted-foreground mt-0.5 truncate">
            {latestOrder ? formatDateOnly(latestOrder.placedAt) : "No orders placed"}
          </div>
        </div>

        <div className="bg-white p-3.5 rounded-xl border border-dairy-subtle shadow-xs">
          <div className="text-[10px] uppercase font-bold text-muted-foreground tracking-wider">
            Last Payment
          </div>
          <div className="mt-1 font-mono text-xs font-bold text-emerald-700 truncate">
            {latestPayment
              ? formatCurrency(Number(latestPayment.amountReceived || latestPayment.amount))
              : "₹0.00"}
          </div>
          <div className="text-[10px] text-muted-foreground mt-0.5 truncate">
            {latestPayment
              ? `${latestPayment.paymentMethod} · ${latestPayment.paymentStatus}`
              : "No payments recorded"}
          </div>
        </div>

        <div className="bg-white p-3.5 rounded-xl border border-dairy-subtle shadow-xs">
          <div className="text-[10px] uppercase font-bold text-muted-foreground tracking-wider">
            Daily Milk Drop
          </div>
          <div className="mt-1 font-serif text-xl font-bold font-mono text-primary">
            {retailer.dailyMilkDemandLiters}L
          </div>
          <div className="text-[10px] text-muted-foreground mt-0.5">
            Estimated daily demand
          </div>
        </div>
      </section>

      {/* ========================================================================= */}
      {/* 3. TABBED NAVIGATION BAR (7 SECTIONS)                                     */}
      {/* ========================================================================= */}
      <div className="border-b border-dairy-subtle">
        <nav className="flex space-x-6 overflow-x-auto text-xs font-bold">
          {(
            [
              { key: "overview", label: "Overview", icon: Building2 },
              {
                key: "orders",
                label: `Orders (${ordersTab.data.totalCount})`,
                icon: ShoppingCart,
              },
              {
                key: "payments",
                label: `Payments (${paymentsTab.data.totalCount})`,
                icon: IndianRupee,
              },
              {
                key: "invoices",
                label: `Invoices (${invoicesTab.data.totalCount})`,
                icon: FileText,
              },
              {
                key: "deliveries",
                label: `Deliveries (${deliveriesTab.data.totalCount})`,
                icon: Truck,
              },
              { key: "analytics", label: "Analytics", icon: BarChart3 },
              { key: "timeline", label: "Activity Timeline", icon: History },
            ] as const
          ).map((tab) => (
            <button
              key={tab.key}
              type="button"
              onClick={() => setActiveTab(tab.key)}
              className={cn(
                "flex items-center gap-2 py-3 border-b-2 transition-colors shrink-0",
                activeTab === tab.key
                  ? "border-primary text-primary"
                  : "border-transparent text-muted-foreground hover:text-dairy-dark"
              )}
            >
              <tab.icon className="h-4 w-4" />
              <span>{tab.label}</span>
            </button>
          ))}
        </nav>
      </div>

      {/* ========================================================================= */}
      {/* 4. TAB CONTENT AREAS                                                      */}
      {/* ========================================================================= */}

      {/* TAB 1: OVERVIEW */}
      {activeTab === "overview" && (
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
          {/* Business & Legal Profile (8 cols) */}
          <div className="lg:col-span-8 bg-white p-5 rounded-2xl border border-dairy-subtle shadow-xs space-y-5">
            <h3 className="font-serif text-base font-bold text-primary pb-2 border-b border-dairy-subtle">
              Retailer Registration &amp; Commercial Identification
            </h3>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 text-xs">
              <div className="space-y-1">
                <span className="text-[11px] font-bold uppercase text-muted-foreground">
                  FSSAI License Registration
                </span>
                <p className="font-mono font-bold text-dairy-dark">
                  {retailer.fssaiNumber || "Not provided"}
                </p>
                <p className="text-[11px] text-muted-foreground">
                  Food business operator registration
                </p>
              </div>

              <div className="space-y-1">
                <span className="text-[11px] font-bold uppercase text-muted-foreground">
                  GST Status (Rule 4.5)
                </span>
                <p className="font-bold text-emerald-800">
                  Exempt Primary Agricultural Commodity
                </p>
                <p className="text-[11px] text-muted-foreground">
                  Commercial Non-GST farm billing applies
                </p>
              </div>

              <div className="space-y-1">
                <span className="text-[11px] font-bold uppercase text-muted-foreground">
                  Primary Shop &amp; Delivery Address
                </span>
                <p className="font-medium text-dairy-dark">
                  {retailer.deliveryAddress}
                </p>
                <p className="text-[11px] text-muted-foreground">
                  {retailer.area}, {retailer.city}
                  {retailer.district ? `, ${retailer.district}` : ""} •{" "}
                  {retailer.state} - {retailer.pincode}
                </p>
              </div>

              <div className="space-y-1">
                <span className="text-[11px] font-bold uppercase text-muted-foreground">
                  Payment Policy (No Credit)
                </span>
                <p className="font-bold text-primary">
                  Pay Online or Cash on Delivery
                </p>
                <p className="text-[11px] text-muted-foreground">
                  No store credit or wallet. One unpaid bill must be cleared
                  before ordering again.
                </p>
              </div>
            </div>

            {/* Saved Retailer Addresses (retailer_addresses) */}
            <div className="pt-3 border-t border-dairy-subtle">
              <h4 className="font-bold text-xs text-dairy-dark mb-2">
                Saved Delivery Addresses ({retailer.addresses.length})
              </h4>
              {retailer.addresses.length === 0 ? (
                <div className="p-3 rounded-xl border border-dashed border-dairy-subtle text-xs text-muted-foreground">
                  No additional saved delivery addresses recorded; primary
                  shop delivery address applies.
                </div>
              ) : (
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                  {retailer.addresses.map((addr) => (
                    <div
                      key={addr.id}
                      className="p-3 rounded-xl border border-dairy-subtle bg-dairy-surface-low/40 text-xs space-y-1"
                    >
                      <div className="flex items-center justify-between gap-2">
                        <span className="font-bold text-dairy-dark">
                          {addr.title}
                        </span>
                        {addr.isDefault && (
                          <span className="px-2 py-0.5 rounded-full bg-primary/10 text-primary text-[10px] font-bold">
                            Default
                          </span>
                        )}
                      </div>
                      <p className="text-dairy-dark">
                        {addr.street}, {addr.area}, {addr.city} - {addr.pincode}
                      </p>
                      <p className="text-[11px] text-muted-foreground">
                        Contact: {addr.contactPerson} ({addr.contactPhone})
                      </p>
                      {addr.dropInstructions && (
                        <p className="text-[11px] text-muted-foreground">
                          Note: {addr.dropInstructions}
                        </p>
                      )}
                    </div>
                  ))}
                </div>
              )}
            </div>

            {/* Verification Documents List */}
            <div className="pt-3 border-t border-dairy-subtle">
              <div className="flex flex-wrap items-center justify-between gap-2 mb-2">
                <h4 className="font-bold text-xs text-dairy-dark">
                  KYC &amp; Outlet Verification Documents (
                  {retailer.documents.length})
                </h4>
                {!permissions?.canManageRetailers && (
                  <span className="text-[10px] text-muted-foreground">
                    File previews &amp; verification require Accounts Executive
                    or Super Admin
                  </span>
                )}
              </div>
              {retailer.documents.length === 0 ? (
                <div className="p-3 rounded-xl border border-dashed border-dairy-subtle text-xs text-muted-foreground">
                  No KYC documents uploaded by this retailer yet.
                </div>
              ) : (
                <div className="space-y-2">
                  {retailer.documents.map((doc) => (
                    <div
                      key={doc.id}
                      className="p-3 rounded-xl border border-dairy-subtle bg-dairy-surface-low/40 flex flex-col sm:flex-row sm:items-center justify-between gap-3 text-xs"
                    >
                      <div className="flex items-start gap-2.5">
                        <FileText className="h-4 w-4 text-primary shrink-0 mt-0.5" />
                        <div>
                          <div className="flex flex-wrap items-center gap-2">
                            <span className="font-semibold text-dairy-dark">
                              {doc.title}
                            </span>
                            <span className="text-[10px] font-mono px-1.5 py-0.5 rounded bg-white border border-dairy-subtle text-muted-foreground">
                              {doc.documentType}
                            </span>
                            {doc.fileNumber && (
                              <span className="font-mono text-muted-foreground">
                                ({doc.fileNumber})
                              </span>
                            )}
                          </div>
                          <div className="text-[11px] text-muted-foreground mt-0.5">
                            Submitted: {formatDateOnly(doc.createdAt)}
                            {doc.verifiedAt
                              ? ` • Verified: ${formatDateOnly(doc.verifiedAt)}`
                              : ""}
                          </div>
                        </div>
                      </div>
                      <div className="flex flex-wrap items-center gap-2">
                        <Badge
                          variant={getDocumentBadgeVariant(doc.status)}
                          showDot
                        >
                          {doc.status}
                        </Badge>

                        {permissions?.canManageRetailers && (
                          <>
                            <button
                              type="button"
                              onClick={() =>
                                setSelectedDocument({ doc, mode: "preview" })
                              }
                              className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg bg-white border border-dairy-subtle text-[11px] font-semibold text-primary hover:bg-dairy-surface-low"
                            >
                              <Eye className="h-3.5 w-3.5" />
                              <span>Preview</span>
                            </button>

                            {doc.status === "PENDING_REVIEW" && (
                              <>
                                <button
                                  type="button"
                                  onClick={() =>
                                    setSelectedDocument({ doc, mode: "verify" })
                                  }
                                  className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg bg-emerald-600 hover:bg-emerald-700 text-white text-[11px] font-bold"
                                >
                                  <CheckCircle2 className="h-3.5 w-3.5" />
                                  <span>Verify</span>
                                </button>
                                <button
                                  type="button"
                                  onClick={() =>
                                    setSelectedDocument({ doc, mode: "reject" })
                                  }
                                  className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg border border-rose-200 text-rose-700 hover:bg-rose-50 text-[11px] font-bold"
                                >
                                  <XCircle className="h-3.5 w-3.5" />
                                  <span>Reject</span>
                                </button>
                              </>
                            )}
                          </>
                        )}
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </div>
          </div>

          {/* Quick Delivery Slot Card (4 cols) */}
          <div className="lg:col-span-4 bg-white p-5 rounded-2xl border border-dairy-subtle shadow-xs space-y-3">
            <h3 className="font-serif text-base font-bold text-primary pb-2 border-b border-dairy-subtle">
              Morning Delivery Time
            </h3>
            <div className="space-y-2 text-xs">
              <div className="p-3 rounded-xl bg-dairy-surface-low border border-dairy-subtle">
                <span className="text-[10px] text-muted-foreground uppercase font-bold block">
                  Morning Window
                </span>
                <span className="font-bold text-primary text-sm mt-0.5 block">
                  {retailer.deliverySlot}
                </span>
                <span className="text-[11px] text-muted-foreground block mt-1">
                  Fresh morning shop delivery
                </span>
              </div>

              <div className="p-3 rounded-xl bg-dairy-surface-low border border-dairy-subtle">
                <span className="text-[10px] text-muted-foreground uppercase font-bold block">
                  Latest Dispatch Driver &amp; Van
                </span>
                <span className="font-semibold text-dairy-dark mt-0.5 block">
                  {latestDelivery
                    ? `${latestDelivery.driverName || "Unassigned"}${
                        latestDelivery.driverPhone
                          ? ` · ${latestDelivery.driverPhone}`
                          : ""
                      } (${latestDelivery.commonVanInfo})`
                    : "No delivery dispatched yet"}
                </span>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* TAB 2: ORDERS */}
      {activeTab === "orders" && (
        <div className="bg-white rounded-2xl border border-dairy-subtle shadow-xs overflow-hidden">
          <div className="p-4 bg-dairy-surface-low border-b border-dairy-subtle flex items-center justify-between">
            <div>
              <h3 className="font-serif text-base font-bold text-primary">
                Order Fulfillment Registry
              </h3>
              <p className="text-xs text-muted-foreground">
                Showing scoped orders for {retailer.businessName}
              </p>
            </div>
            <span className="text-xs font-mono font-bold text-primary">
              {ordersTab.data.totalCount} Orders Recorded
            </span>
          </div>

          {ordersTab.error ? (
            <div className="p-6 text-center text-xs text-rose-700 space-y-2">
              <p>{ordersTab.error}</p>
              <button
                type="button"
                onClick={() =>
                  void loadOrdersPage(retailer.id, ordersTab.data.page)
                }
                className="px-3 py-1.5 rounded-lg bg-primary text-white font-bold"
              >
                Retry
              </button>
            </div>
          ) : ordersTab.isLoading && ordersTab.data.items.length === 0 ? (
            <div className="p-6 text-center text-xs text-muted-foreground">
              Loading orders...
            </div>
          ) : ordersTab.data.items.length === 0 ? (
            <div className="p-8 text-center text-xs text-muted-foreground">
              No orders placed by this retailer yet.
            </div>
          ) : (
            <>
              <div className="overflow-x-auto">
                <table className="w-full text-left border-collapse text-xs">
                  <thead>
                    <tr className="border-b border-dairy-subtle text-muted-foreground uppercase text-[10px] font-bold tracking-wider">
                      <th className="py-2.5 px-4">Order Code</th>
                      <th className="py-2.5 px-4">Placed At</th>
                      <th className="py-2.5 px-4">Items Summary</th>
                      <th className="py-2.5 px-4">Order Status</th>
                      <th className="py-2.5 px-4">Payment Status</th>
                      <th className="py-2.5 px-4">Delivery Status</th>
                      <th className="py-2.5 px-4 text-right">
                        Total (Non-GST)
                      </th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-dairy-subtle/70">
                    {ordersTab.data.items.map((order) => {
                      const isPaid = order.paymentStatus === "PAID";
                      const isProcessing = order.paymentStatus === "PROCESSING";
                      return (
                        <tr
                          key={order.id}
                          className="hover:bg-dairy-surface-low/60 transition-colors"
                        >
                          <td className="py-3 px-4 font-mono font-bold text-primary">
                            {order.orderCode}
                          </td>
                          <td className="py-3 px-4 text-muted-foreground">
                            {formatDateTime(order.placedAt)}
                          </td>
                          <td className="py-3 px-4 font-medium text-dairy-dark">
                            {order.items.length > 0
                              ? order.items
                                  .map(
                                    (i) =>
                                      `${i.productName} ${i.packSize} (${i.quantity})`
                                  )
                                  .join(", ")
                              : "—"}
                          </td>
                          <td className="py-3 px-4">
                            <Badge variant={getOrderBadgeVariant(order.orderStatus)}>
                              {order.orderStatus}
                            </Badge>
                          </td>
                          <td className="py-3 px-4">
                            <Badge
                              variant={
                                isPaid
                                  ? "paid"
                                  : isProcessing
                                  ? "processing"
                                  : "pending"
                              }
                            >
                              {order.paymentStatus} ({order.paymentMethod})
                            </Badge>
                          </td>
                          <td className="py-3 px-4">
                            <Badge variant="outline">
                              {order.deliveryStatus}
                            </Badge>
                          </td>
                          <td className="py-3 px-4 text-right font-mono font-bold text-dairy-dark">
                            {formatCurrency(Number(order.totalPayable))}
                          </td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </div>
              <TabPagination
                page={ordersTab.data.page}
                pageSize={ordersTab.data.pageSize}
                totalCount={ordersTab.data.totalCount}
                isLoading={ordersTab.isLoading}
                onPageChange={(nextPage) =>
                  void loadOrdersPage(retailer.id, nextPage)
                }
              />
            </>
          )}
        </div>
      )}

      {/* TAB 3: PAYMENTS */}
      {activeTab === "payments" && (
        <div className="bg-white rounded-2xl border border-dairy-subtle shadow-xs p-5 space-y-4">
          <div className="flex items-center justify-between pb-3 border-b border-dairy-subtle">
            <div>
              <h3 className="font-serif text-base font-bold text-primary">
                Payment History &amp; Receipts
              </h3>
              <p className="text-xs text-muted-foreground">
                Scoped payment records for {retailer.businessName}
              </p>
            </div>
            {permissions?.canRecordPayments && (
              <Link
                href="/payments"
                className="px-3 py-1.5 rounded-xl bg-primary hover:bg-primary-container text-white text-xs font-bold flex items-center gap-1 shadow-2xs"
              >
                <PlusCircle className="h-3.5 w-3.5" />
                <span>Record Cash Payment</span>
              </Link>
            )}
          </div>

          {paymentsTab.error ? (
            <div className="p-6 text-center text-xs text-rose-700 space-y-2">
              <p>{paymentsTab.error}</p>
              <button
                type="button"
                onClick={() =>
                  void loadPaymentsPage(retailer.id, paymentsTab.data.page)
                }
                className="px-3 py-1.5 rounded-lg bg-primary text-white font-bold"
              >
                Retry
              </button>
            </div>
          ) : paymentsTab.isLoading && paymentsTab.data.items.length === 0 ? (
            <div className="p-6 text-center text-xs text-muted-foreground">
              Loading payments...
            </div>
          ) : paymentsTab.data.items.length === 0 ? (
            <div className="p-6 text-center text-xs text-muted-foreground bg-dairy-surface-low rounded-xl border border-dairy-subtle">
              No payment records found for this shop yet.
            </div>
          ) : (
            <div className="space-y-3">
              {paymentsTab.data.items.map((pay) => {
                const isPaid = pay.paymentStatus === "PAID";
                const isPendingPay =
                  pay.paymentStatus === "PENDING" ||
                  pay.paymentStatus === "PARTIALLY_PAID";
                return (
                  <div
                    key={pay.id}
                    className={cn(
                      "p-4 rounded-xl border flex items-center justify-between text-xs",
                      isPendingPay
                        ? "border-amber-300 bg-amber-50/60"
                        : "border-dairy-subtle bg-dairy-surface-low/50"
                    )}
                  >
                    <div className="flex items-center gap-3">
                      <div
                        className={cn(
                          "w-8 h-8 rounded-lg flex items-center justify-center font-bold",
                          isPaid
                            ? "bg-emerald-100 text-emerald-800"
                            : isPendingPay
                            ? "bg-amber-200 text-amber-900"
                            : "bg-rose-100 text-rose-800"
                        )}
                      >
                        {isPendingPay ? "!" : "₹"}
                      </div>
                      <div>
                        <p className="font-bold text-dairy-dark">
                          {pay.receiptNumber
                            ? `Cash Receipt #${pay.receiptNumber}`
                            : pay.providerPaymentId
                            ? `Ref #${pay.providerPaymentId}`
                            : pay.paymentCode}{" "}
                          {pay.orderCode ? `· Order ${pay.orderCode}` : ""}
                        </p>
                        <p className="text-[11px] text-muted-foreground">
                          {formatDateTime(pay.verifiedAt || pay.createdAt)} •{" "}
                          {pay.paymentMethod}
                          {pay.recordedByAdminName
                            ? ` • By ${pay.recordedByAdminName}`
                            : ""}
                        </p>
                        {pay.notes && (
                          <p className="text-[11px] text-muted-foreground mt-0.5">
                            {pay.notes}
                          </p>
                        )}
                      </div>
                    </div>
                    <div
                      className={cn(
                        "text-right font-mono font-bold",
                        isPaid
                          ? "text-emerald-800"
                          : isPendingPay
                          ? "text-amber-800"
                          : "text-rose-700"
                      )}
                    >
                      {formatCurrency(Number(pay.amount))}
                      <span className="block text-[10px] font-semibold uppercase">
                        {pay.paymentStatus}
                      </span>
                    </div>
                  </div>
                );
              })}
              <TabPagination
                page={paymentsTab.data.page}
                pageSize={paymentsTab.data.pageSize}
                totalCount={paymentsTab.data.totalCount}
                isLoading={paymentsTab.isLoading}
                onPageChange={(nextPage) =>
                  void loadPaymentsPage(retailer.id, nextPage)
                }
              />
            </div>
          )}
        </div>
      )}

      {/* TAB 4: INVOICES (RULE 4.5 NON-GST) */}
      {activeTab === "invoices" && (
        <div className="bg-white rounded-2xl border border-dairy-subtle shadow-xs p-5 space-y-4">
          <div className="flex items-center justify-between pb-3 border-b border-dairy-subtle">
            <div>
              <h3 className="font-serif text-base font-bold text-primary">
                Non-GST Farm Bills
              </h3>
              <p className="text-xs text-muted-foreground">
                Commercial bills issued to {retailer.businessName} (Exempt from
                GST)
              </p>
            </div>
            <Link
              href="/invoices"
              className="text-xs font-bold text-primary hover:text-secondary flex items-center gap-1"
            >
              <Download className="h-4 w-4" />
              <span>Open Bills Page</span>
            </Link>
          </div>

          {invoicesTab.error ? (
            <div className="p-6 text-center text-xs text-rose-700 space-y-2">
              <p>{invoicesTab.error}</p>
              <button
                type="button"
                onClick={() =>
                  void loadInvoicesPage(retailer.id, invoicesTab.data.page)
                }
                className="px-3 py-1.5 rounded-lg bg-primary text-white font-bold"
              >
                Retry
              </button>
            </div>
          ) : invoicesTab.isLoading && invoicesTab.data.items.length === 0 ? (
            <div className="p-6 text-center text-xs text-muted-foreground">
              Loading commercial invoices...
            </div>
          ) : invoicesTab.data.items.length === 0 ? (
            <div className="p-6 text-center text-xs text-muted-foreground bg-dairy-surface-low rounded-xl border border-dairy-subtle">
              No commercial bills generated for this shop yet.
            </div>
          ) : (
            <div className="space-y-3">
              {invoicesTab.data.items.map((inv) => {
                const isSettled =
                  Number(inv.balanceDue) === 0 && inv.status !== "VOIDED";
                return (
                  <div
                    key={inv.id}
                    className="p-4 rounded-xl border border-dairy-subtle bg-white flex items-center justify-between text-xs"
                  >
                    <div className="flex items-center gap-3">
                      <FileText className="h-5 w-5 text-primary" />
                      <div>
                        <p className="font-mono font-bold text-primary">
                          {inv.invoiceNumber}
                        </p>
                        <p className="text-[11px] text-muted-foreground">
                          Issued: {formatDateOnly(inv.invoiceDate)}
                          {inv.orderCode ? ` • Order: ${inv.orderCode}` : ""} •{" "}
                          {inv.version}
                        </p>
                      </div>
                    </div>
                    <div className="flex items-center gap-4">
                      <div
                        className={cn(
                          "text-right font-mono font-bold",
                          isSettled ? "text-emerald-800" : "text-dairy-dark"
                        )}
                      >
                        {formatCurrency(Number(inv.totalPayable))}
                        <span
                          className={cn(
                            "block text-[10px] font-semibold",
                            inv.status === "VOIDED"
                              ? "text-rose-600"
                              : isSettled
                              ? "text-emerald-700"
                              : "text-amber-700"
                          )}
                        >
                          {inv.status === "VOIDED"
                            ? "Voided"
                            : isSettled
                            ? "Settled"
                            : `Balance Due: ${formatCurrency(Number(inv.balanceDue))}`}
                        </span>
                      </div>
                      <Link
                        href="/invoices"
                        className="px-2.5 py-1 rounded-lg border border-dairy-subtle hover:bg-dairy-surface-low text-xs font-bold text-primary"
                      >
                        View Bill
                      </Link>
                    </div>
                  </div>
                );
              })}
              <TabPagination
                page={invoicesTab.data.page}
                pageSize={invoicesTab.data.pageSize}
                totalCount={invoicesTab.data.totalCount}
                isLoading={invoicesTab.isLoading}
                onPageChange={(nextPage) =>
                  void loadInvoicesPage(retailer.id, nextPage)
                }
              />
            </div>
          )}
        </div>
      )}

      {/* TAB 5: DELIVERIES */}
      {activeTab === "deliveries" && (
        <div className="bg-white rounded-2xl border border-dairy-subtle shadow-xs p-5 space-y-4">
          <div className="flex items-center justify-between pb-3 border-b border-dairy-subtle">
            <div>
              <h3 className="font-serif text-base font-bold text-primary">
                Morning Deliveries &amp; Driver Info
              </h3>
              <p className="text-xs text-muted-foreground">
                Driver name, phone number, van info, and delivery progress
              </p>
            </div>
            <Link
              href="/deliveries"
              className="text-xs font-bold text-primary hover:text-secondary flex items-center gap-1"
            >
              <span>Manage Deliveries →</span>
            </Link>
          </div>

          {deliveriesTab.error ? (
            <div className="p-6 text-center text-xs text-rose-700 space-y-2">
              <p>{deliveriesTab.error}</p>
              <button
                type="button"
                onClick={() =>
                  void loadDeliveriesPage(retailer.id, deliveriesTab.data.page)
                }
                className="px-3 py-1.5 rounded-lg bg-primary text-white font-bold"
              >
                Retry
              </button>
            </div>
          ) : deliveriesTab.isLoading &&
            deliveriesTab.data.items.length === 0 ? (
            <div className="p-6 text-center text-xs text-muted-foreground">
              Loading deliveries...
            </div>
          ) : deliveriesTab.data.items.length === 0 ? (
            <div className="p-4 rounded-xl bg-dairy-surface-low border border-dairy-subtle flex items-center justify-between text-xs">
              <div className="flex items-center gap-3">
                <Truck className="h-5 w-5 text-secondary" />
                <div>
                  <p className="font-bold text-dairy-dark">
                    Morning Slot: {retailer.deliverySlot}
                  </p>
                  <p className="text-[11px] text-muted-foreground">
                    No deliveries recorded for this shop yet.
                  </p>
                </div>
              </div>
            </div>
          ) : (
            <div className="space-y-3">
              {deliveriesTab.data.items.map((del) => (
                <div
                  key={del.id}
                  className="p-4 rounded-xl bg-dairy-surface-low border border-dairy-subtle flex flex-col sm:flex-row sm:items-center justify-between gap-2 text-xs"
                >
                  <div className="flex items-center gap-3">
                    <Truck className="h-5 w-5 text-secondary shrink-0" />
                    <div>
                      <p className="font-bold text-dairy-dark">
                        {del.deliveryCode}
                        {del.orderCode ? ` · Order ${del.orderCode}` : ""} •{" "}
                        {del.scheduledSlot}
                      </p>
                      <p className="text-[11px] text-muted-foreground">
                        Driver: {del.driverName || "Not assigned"}
                        {del.driverPhone ? ` (${del.driverPhone})` : ""} •{" "}
                        {del.commonVanInfo}
                      </p>
                      {del.failureReason && (
                        <p className="text-[11px] text-rose-700 mt-0.5">
                          Issue: {del.failureReason}
                        </p>
                      )}
                    </div>
                  </div>
                  <Badge
                    variant={
                      del.deliveryStatus === "DELIVERED"
                        ? "delivered"
                        : "confirmed"
                    }
                  >
                    {del.deliveryStatus.replace(/_/g, " ")}
                  </Badge>
                </div>
              ))}
              <TabPagination
                page={deliveriesTab.data.page}
                pageSize={deliveriesTab.data.pageSize}
                totalCount={deliveriesTab.data.totalCount}
                isLoading={deliveriesTab.isLoading}
                onPageChange={(nextPage) =>
                  void loadDeliveriesPage(retailer.id, nextPage)
                }
              />
            </div>
          )}
        </div>
      )}

      {/* TAB 6: ANALYTICS */}
      {activeTab === "analytics" && (
        <div className="bg-white rounded-2xl border border-dairy-subtle shadow-xs p-5 space-y-4">
          <h3 className="font-serif text-base font-bold text-primary pb-3 border-b border-dairy-subtle">
            Shop Order Summary
          </h3>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-4 text-xs">
            <div className="p-4 rounded-xl bg-dairy-surface-low border border-dairy-subtle">
              <span className="text-[10px] uppercase font-bold text-muted-foreground block">
                Est. Daily Milk Demand
              </span>
              <span className="text-2xl font-bold font-mono text-primary mt-1 block">
                {retailer.dailyMilkDemandLiters} Liters
              </span>
              <span className="text-[11px] text-muted-foreground mt-0.5 block">
                Recorded shop profile quota
              </span>
            </div>

            <div className="p-4 rounded-xl bg-dairy-surface-low border border-dairy-subtle">
              <span className="text-[10px] uppercase font-bold text-muted-foreground block">
                Average Order Value
              </span>
              <span className="text-2xl font-bold font-mono text-primary mt-1 block">
                {formatCurrency(
                  retailer.totalOrdersCount > 0
                    ? Math.round(totalBilled / retailer.totalOrdersCount)
                    : 0
                )}
              </span>
              <span className="text-[11px] text-muted-foreground mt-0.5 block">
                Across {retailer.totalOrdersCount} non-cancelled orders
              </span>
            </div>

            <div className="p-4 rounded-xl bg-dairy-surface-low border border-dairy-subtle">
              <span className="text-[10px] uppercase font-bold text-muted-foreground block">
                Paid Ratio
              </span>
              <span className="text-2xl font-bold font-mono text-emerald-700 mt-1 block">
                {liveSettlementPercent}%
              </span>
              <span className="text-[11px] text-muted-foreground mt-0.5 block">
                {formatCurrency(totalPaymentsReceived)} of{" "}
                {formatCurrency(totalBilled)}
              </span>
            </div>
          </div>
        </div>
      )}

      {/* TAB 7: TIMELINE */}
      {activeTab === "timeline" && (
        <div className="bg-white rounded-2xl border border-dairy-subtle shadow-xs p-5 space-y-4">
          <h3 className="font-serif text-base font-bold text-primary pb-3 border-b border-dairy-subtle">
            Retailer Activity Timeline
          </h3>

          {retailer.timeline.length === 0 ? (
            <div className="p-6 text-center text-xs text-muted-foreground bg-dairy-surface-low rounded-xl border border-dairy-subtle">
              No timeline events recorded for this retailer yet.
            </div>
          ) : (
            <div className="space-y-4">
              {retailer.timeline.map((event) => (
                <div key={event.id} className="flex items-start gap-3 text-xs">
                  <div className="h-7 w-7 rounded-lg bg-dairy-surface-low border border-dairy-subtle flex items-center justify-center shrink-0 text-primary mt-0.5 font-bold">
                    •
                  </div>
                  <div className="flex-1 min-w-0">
                    <div className="flex flex-wrap items-center justify-between gap-2">
                      <div className="flex items-center gap-2">
                        <span className="font-bold text-dairy-dark">
                          {event.title}
                        </span>
                        <span className="text-[10px] font-mono px-1.5 py-0.5 rounded bg-dairy-surface-low border border-dairy-subtle text-primary">
                          {event.category}
                        </span>
                      </div>
                      <span className="text-[10px] font-mono text-muted-foreground shrink-0">
                        {formatDateTime(event.timestamp)}
                      </span>
                    </div>
                    <p className="text-[11px] text-muted-foreground mt-0.5">
                      {event.description}
                    </p>
                    <p className="text-[10px] text-primary/80 font-medium mt-1">
                      by {event.actor} ({event.actorRole})
                    </p>
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>
      )}

      {/* Modals */}
      {permissions?.canManageRetailers && isApprovalOpen && (
        <RetailerApprovalModal
          retailer={retailer}
          isOpen={isApprovalOpen}
          onClose={() => setIsApprovalOpen(false)}
          onApprove={handleApprove}
        />
      )}

      {permissions?.canManageRetailers && actionTarget && (
        <RetailerConfirmActionModal
          retailer={retailer}
          actionType={actionTarget}
          isOpen={!!actionTarget}
          externalError={actionError}
          onClose={() => {
            setActionError(null);
            setActionTarget(null);
          }}
          onConfirm={handleSensitiveAction}
        />
      )}

      {permissions?.canManageRetailers && isEditOpen && (
        <RetailerEditModal
          retailer={retailer}
          isOpen={isEditOpen}
          onClose={() => setIsEditOpen(false)}
          onSave={handleSaveInfo}
        />
      )}

      {permissions?.canManageRetailers && selectedDocument && (
        <RetailerDocumentModal
          document={selectedDocument.doc}
          retailerBusinessName={retailer.businessName}
          isOpen={!!selectedDocument}
          initialMode={selectedDocument.mode}
          canManage={Boolean(permissions?.canManageRetailers)}
          onClose={() => setSelectedDocument(null)}
          onGetSignedUrl={handleGetDocumentSignedUrl}
          onVerifyDocument={handleVerifyDocument}
        />
      )}
    </div>
  );
}
