"use client";

import { useState, useMemo, useEffect, useCallback } from "react";
import {
  Truck,
  MapPin,
  CheckCircle2,
  AlertTriangle,
  Download,
  Kanban,
  Table as TableIcon,
  Search,
  RefreshCw,
  AlertCircle,
  ChevronLeft,
  ChevronRight,
} from "lucide-react";
import { useAdminAuth } from "@/components/auth/AuthContext";
import { DeliveryStatus, Order } from "@/lib/contracts/order";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import {
  DeliveryDashboardStats,
  DeliveryHistoryItem,
  LiveDeliveryConsignment,
} from "@/lib/repositories/deliveries-repository";
import { DeliveriesService } from "@/lib/services/deliveries-service";
import { DeliveryUpdateDrawer } from "@/components/features/deliveries/DeliveryUpdateDrawer";
import { DeliveryAssignModal } from "@/components/features/deliveries/DeliveryAssignModal";
import { downloadCsvFile } from "@/lib/mock/store-sync";
import { cn } from "@/lib/utils";

const EMPTY_STATS: DeliveryDashboardStats = {
  total: 0,
  notAssigned: 0,
  assigned: 0,
  pickedUp: 0,
  outForDelivery: 0,
  delivered: 0,
  failed: 0,
};

function toModalOrder(c: LiveDeliveryConsignment): Order {
  return {
    id: c.orderId,
    orderCode: c.orderCode,
    consignmentId: c.id,
    retailerId: c.retailerId,
    retailerBusinessName: c.retailerName,
    retailerPhone: c.retailerPhone,
    retailerArea: c.area,
    orderDate: c.createdAtFormatted,
    orderStatus: c.orderStatus,
    paymentStatus: "PENDING",
    deliveryStatus: c.deliveryStatus,
    paymentMethod: c.paymentMethod,
    items: [],
    subtotal: c.orderTotal,
    deliveryCharge: 0,
    totalPayable: c.orderTotal,
    deliveryAddress: c.deliveryAddress,
    deliveryDriverName: c.driverName || undefined,
    deliveryDriverPhone: c.driverPhone || undefined,
    deliveryVehicleNumber: c.commonVanInfo,
  };
}

export default function DeliveriesPage() {
  const { role, user } = useAdminAuth();
  const supabase = useMemo(() => createSupabaseBrowserClient(), []);
  const deliveriesService = useMemo(() => new DeliveriesService(supabase), [supabase]);

  const [consignments, setConsignments] = useState<LiveDeliveryConsignment[]>([]);
  const [totalCount, setTotalCount] = useState(0);
  const [stats, setStats] = useState<DeliveryDashboardStats>(EMPTY_STATS);
  const [isLoading, setIsLoading] = useState(true);
  const [isMutating, setIsMutating] = useState(false);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);

  // Filters, sorting, pagination
  const [searchQuery, setSearchQuery] = useState("");
  const [statusFilter, setStatusFilter] = useState<DeliveryStatus | "all">("all");
  const [dateFilter, setDateFilter] = useState<"all" | "today" | "yesterday">("all");
  const [sortOrder, setSortOrder] = useState<"newest" | "oldest">("newest");
  const [currentPage, setCurrentPage] = useState(1);
  const pageSize = 20;
  const [viewMode, setViewMode] = useState<"board" | "table">("board");

  // Drawer & Modal state
  const [selectedConsignment, setSelectedConsignment] =
    useState<LiveDeliveryConsignment | null>(null);
  const [selectedHistory, setSelectedHistory] = useState<DeliveryHistoryItem[]>([]);
  const [assigningConsignment, setAssigningConsignment] =
    useState<LiveDeliveryConsignment | null>(null);

  // Toast feedback
  const [toastMessage, setToastMessage] = useState<string | null>(null);

  const showToast = useCallback((msg: string) => {
    setToastMessage(msg);
    setTimeout(() => {
      setToastMessage(null);
    }, 3500);
  }, []);

  const fetchDeliveries = useCallback(async () => {
    setIsLoading(true);
    setErrorMessage(null);
    try {
      const result = await deliveriesService.listDeliveries({
        page: currentPage,
        pageSize,
        search: searchQuery,
        status: statusFilter,
        dateFilter,
        sortOrder,
      });
      setConsignments(result.deliveries);
      setTotalCount(result.totalCount);
      setStats(result.stats);
    } catch (err) {
      setErrorMessage(
        err instanceof Error
          ? err.message
          : "Unable to load deliveries from Supabase."
      );
    } finally {
      setIsLoading(false);
    }
  }, [
    deliveriesService,
    currentPage,
    pageSize,
    searchQuery,
    statusFilter,
    dateFilter,
    sortOrder,
  ]);

  const openDrawer = useCallback(
    async (c: LiveDeliveryConsignment) => {
      setSelectedConsignment(c);
      setSelectedHistory([]);
      try {
        const hist = await deliveriesService.getDeliveryHistory(c.deliveryId);
        setSelectedHistory(hist);
      } catch {
        setSelectedHistory([]);
      }
    },
    [deliveriesService]
  );

  useEffect(() => {
    fetchDeliveries();
  }, [fetchDeliveries]);

  useEffect(() => {
    const unsubscribe = deliveriesService.subscribeToDeliveries(() => {
      fetchDeliveries();
    });
    return unsubscribe;
  }, [deliveriesService, fetchDeliveries]);

  useEffect(() => {
    setCurrentPage(1);
  }, [searchQuery, statusFilter, dateFilter, sortOrder]);

  const totalPages = Math.max(1, Math.ceil(totalCount / pageSize));

  const kanbanColumns = useMemo(() => {
    return [
      {
        id: "needs_prep",
        title: "Needs Assignment",
        dotColor: "bg-amber-500",
        items: consignments.filter((c) => c.deliveryStatus === "NOT_ASSIGNED"),
      },
      {
        id: "assigned",
        title: "Assigned (Van Ready)",
        dotColor: "bg-blue-600",
        items: consignments.filter((c) => c.deliveryStatus === "ASSIGNED"),
      },
      {
        id: "picked_up",
        title: "Van Loaded / Picked Up",
        dotColor: "bg-indigo-600",
        items: consignments.filter((c) => c.deliveryStatus === "PICKED_UP"),
      },
      {
        id: "out_for_delivery",
        title: "Out for Delivery",
        dotColor: "bg-purple-600",
        items: consignments.filter((c) => c.deliveryStatus === "OUT_FOR_DELIVERY"),
      },
      {
        id: "delivered",
        title: "Delivered",
        dotColor: "bg-emerald-600",
        items: consignments.filter((c) => c.deliveryStatus === "DELIVERED"),
      },
      {
        id: "failed",
        title: "Delivery Exceptions",
        dotColor: "bg-red-600",
        items: consignments.filter((c) => c.deliveryStatus === "DELIVERY_FAILED"),
      },
    ];
  }, [consignments]);

  const handleConfirmDeliveryUpdate = async (
    deliveryId: string,
    newStatus: DeliveryStatus,
    payload: { failureReason?: string; followUpAction?: string; notes?: string }
  ) => {
    setIsMutating(true);
    try {
      await deliveriesService.updateDeliveryStatus(deliveryId, newStatus, payload);
      await fetchDeliveries();
      setSelectedConsignment(null);
      showToast(`Delivery updated to ${newStatus.replace(/_/g, " ")}.`);
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : "Delivery status update failed."
      );
    } finally {
      setIsMutating(false);
    }
  };

  const handleAssignDriver = async (
    orderId: string,
    driverName: string,
    driverPhone: string,
    commonVanInfo: string
  ) => {
    setIsMutating(true);
    try {
      await deliveriesService.assignDriver(
        orderId,
        driverName,
        driverPhone,
        commonVanInfo
      );
      await fetchDeliveries();
      showToast(`Assigned van driver ${driverName} (${driverPhone}).`);
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : "Unable to assign delivery driver."
      );
    } finally {
      setIsMutating(false);
    }
  };

  const exportManifest = () => {
    downloadCsvFile(
      `yog_milk_deliveries_${new Date().toISOString().slice(0, 10)}.csv`,
      [
        "Delivery ID",
        "Order Code",
        "Shop Name",
        "Shop Phone",
        "Address",
        "Area",
        "Crates",
        "Payment",
        "Status",
        "Driver Name",
        "Driver Phone",
        "Van Info",
      ],
      consignments.map((c) => [
        c.id,
        c.orderCode,
        c.retailerName,
        c.retailerPhone,
        c.deliveryAddress,
        c.area,
        c.cratesCount,
        c.paymentMethod,
        c.deliveryStatus,
        c.driverName,
        c.driverPhone,
        c.commonVanInfo,
      ])
    );
    showToast(`Downloaded CSV with ${consignments.length} deliveries.`);
  };

  return (
    <div className="space-y-5 pb-12 animate-in fade-in duration-300">
      {/* Toast Notification */}
      {toastMessage && (
        <div className="fixed bottom-6 right-6 z-50 flex items-center gap-2.5 px-4 py-3 rounded-xl bg-primary text-white shadow-xl text-xs font-semibold animate-in slide-in-from-bottom-5">
          <CheckCircle2 className="h-4 w-4 text-emerald-400 shrink-0" />
          <span>{toastMessage}</span>
        </div>
      )}

      {/* Page Header */}
      <div className="flex flex-col md:flex-row md:items-end justify-between gap-4 pb-3 border-b border-dairy-subtle">
        <div>
          <div className="flex items-center gap-2 text-xs text-muted-foreground mb-1">
            <span>Operations Console</span>
            <span>/</span>
            <span className="text-primary font-semibold">Dispatch Logistics</span>
          </div>
          <h1 className="font-serif text-2xl md:text-3xl font-bold text-primary tracking-tight">
            Deliveries &amp; Common Van Dispatch
          </h1>
          <p className="text-xs text-muted-foreground mt-0.5">
            Track live delivery progress, assign the common van driver, and synchronize order milestones.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2.5 shrink-0 text-xs">
          <button
            onClick={() => fetchDeliveries()}
            disabled={isLoading}
            className="flex items-center gap-1.5 px-3 py-2 rounded-xl bg-white hover:bg-dairy-surface-low border border-dairy-subtle text-xs font-semibold text-dairy-dark shadow-2xs transition-colors disabled:opacity-50"
          >
            <RefreshCw className={cn("h-4 w-4 text-muted-foreground", isLoading && "animate-spin")} />
            <span>Refresh</span>
          </button>

          <button
            onClick={exportManifest}
            className="flex items-center gap-1.5 px-3 py-2 rounded-xl bg-white hover:bg-dairy-surface-low border border-dairy-subtle text-xs font-semibold text-dairy-dark shadow-2xs transition-colors"
          >
            <Download className="h-4 w-4 text-muted-foreground" />
            <span>Export Manifest</span>
          </button>

          <div className="flex items-center p-1 bg-dairy-surface-low rounded-xl border border-dairy-subtle">
            <button
              onClick={() => setViewMode("board")}
              className={cn(
                "flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-bold transition-all",
                viewMode === "board"
                  ? "bg-primary text-white shadow-2xs"
                  : "text-muted-foreground hover:text-dairy-dark"
              )}
            >
              <Kanban className="h-3.5 w-3.5" />
              <span>Board</span>
            </button>
            <button
              onClick={() => setViewMode("table")}
              className={cn(
                "flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-bold transition-all",
                viewMode === "table"
                  ? "bg-primary text-white shadow-2xs"
                  : "text-muted-foreground hover:text-dairy-dark"
              )}
            >
              <TableIcon className="h-3.5 w-3.5" />
              <span>Manifest Table</span>
            </button>
          </div>
        </div>
      </div>

      {/* Live Delivery Statistics Cards */}
      <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-7 gap-3">
        {[
          { label: "Total", value: stats.total, tone: "text-primary" },
          { label: "Unassigned", value: stats.notAssigned, tone: "text-amber-700" },
          { label: "Assigned", value: stats.assigned, tone: "text-blue-700" },
          { label: "Picked Up", value: stats.pickedUp, tone: "text-indigo-700" },
          { label: "Out for Delivery", value: stats.outForDelivery, tone: "text-purple-700" },
          { label: "Delivered", value: stats.delivered, tone: "text-emerald-700" },
          { label: "Failed", value: stats.failed, tone: "text-red-700" },
        ].map((card) => (
          <div
            key={card.label}
            className="bg-white p-3.5 rounded-2xl border border-dairy-subtle shadow-xs"
          >
            <p className="text-[10px] font-bold uppercase tracking-wider text-muted-foreground">
              {card.label}
            </p>
            <p className={cn("text-xl font-extrabold font-mono mt-1", card.tone)}>
              {card.value}
            </p>
          </div>
        ))}
      </div>

      {/* Error Banner */}
      {errorMessage && (
        <div className="flex items-center justify-between gap-3 p-4 rounded-2xl bg-red-50 border border-red-200 text-red-900 text-xs">
          <div className="flex items-center gap-2">
            <AlertCircle className="h-4 w-4 text-red-600 shrink-0" />
            <span className="font-semibold">{errorMessage}</span>
          </div>
          <button
            onClick={() => fetchDeliveries()}
            className="px-3 py-1.5 rounded-lg bg-red-600 text-white font-bold hover:bg-red-700"
          >
            Retry
          </button>
        </div>
      )}

      {/* Search, Filter & Sort Controls */}
      <div className="bg-white p-3.5 rounded-2xl border border-dairy-subtle shadow-xs grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-12 gap-3 items-center text-xs">
        <div className="lg:col-span-5 relative">
          <Search className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
          <input
            type="text"
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            placeholder="Search delivery code, order code, shop, phone, area, driver..."
            className="w-full pl-9 pr-3 py-2 bg-dairy-surface-low/50 border border-dairy-subtle rounded-xl text-xs"
          />
        </div>
        <div className="lg:col-span-3">
          <select
            value={statusFilter}
            onChange={(e) => setStatusFilter(e.target.value as DeliveryStatus | "all")}
            className="w-full px-3 py-2 bg-dairy-surface-low/50 border border-dairy-subtle rounded-xl text-xs font-semibold"
          >
            <option value="all">Status: All Deliveries</option>
            <option value="NOT_ASSIGNED">Not Assigned</option>
            <option value="ASSIGNED">Assigned</option>
            <option value="PICKED_UP">Picked Up</option>
            <option value="OUT_FOR_DELIVERY">Out for Delivery</option>
            <option value="DELIVERED">Delivered</option>
            <option value="DELIVERY_FAILED">Delivery Failed</option>
          </select>
        </div>
        <div className="lg:col-span-2">
          <select
            value={dateFilter}
            onChange={(e) => setDateFilter(e.target.value as "all" | "today" | "yesterday")}
            className="w-full px-3 py-2 bg-dairy-surface-low/50 border border-dairy-subtle rounded-xl text-xs font-semibold"
          >
            <option value="all">Date: All Runs</option>
            <option value="today">Today</option>
            <option value="yesterday">Yesterday</option>
          </select>
        </div>
        <div className="lg:col-span-2">
          <select
            value={sortOrder}
            onChange={(e) => setSortOrder(e.target.value as "newest" | "oldest")}
            className="w-full px-3 py-2 bg-dairy-surface-low/50 border border-dairy-subtle rounded-xl text-xs font-semibold"
          >
            <option value="newest">Sort: Newest</option>
            <option value="oldest">Sort: Oldest</option>
          </select>
        </div>
      </div>

      {/* Loading State */}
      {isLoading ? (
        <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
          {Array.from({ length: 3 }).map((_, idx) => (
            <div
              key={idx}
              className="h-44 rounded-2xl bg-white border border-dairy-subtle animate-pulse"
            />
          ))}
        </div>
      ) : consignments.length === 0 ? (
        <div className="bg-white rounded-2xl border border-dairy-subtle p-12 text-center text-muted-foreground">
          <Truck className="h-10 w-10 mx-auto mb-2 opacity-40" />
          <p className="font-semibold text-dairy-dark text-sm">No deliveries found</p>
          <p className="text-xs mt-0.5">
            Deliveries appear automatically once retailers place orders.
          </p>
        </div>
      ) : viewMode === "board" ? (
        <div className="flex gap-4 overflow-x-auto pb-4">
          {kanbanColumns.map((col) => (
            <div
              key={col.id}
              className="w-80 shrink-0 bg-dairy-surface-low/60 rounded-2xl border border-dairy-subtle p-3 flex flex-col gap-3"
            >
              <div className="flex items-center justify-between px-1">
                <div className="flex items-center gap-2">
                  <span className={cn("w-2.5 h-2.5 rounded-full", col.dotColor)} />
                  <span className="text-xs font-bold text-dairy-dark">{col.title}</span>
                </div>
                <span className="text-[10px] font-mono font-bold px-2 py-0.5 rounded-full bg-white border border-dairy-subtle">
                  {col.items.length}
                </span>
              </div>

              <div className="space-y-2.5">
                {col.items.map((c) => {
                  const canAssign = deliveriesService.canRoleAssignDriver(
                    role,
                    c.orderStatus,
                    c.deliveryStatus
                  );
                  return (
                    <div
                      key={c.deliveryId}
                      onClick={() => openDrawer(c)}
                      className="bg-white p-3.5 rounded-xl border border-dairy-subtle shadow-2xs hover:border-primary/40 cursor-pointer transition-all space-y-2 text-xs"
                    >
                      <div className="flex items-center justify-between">
                        <span className="font-mono font-bold text-primary">{c.id}</span>
                        <span className="font-mono text-[10px] text-secondary font-bold">
                          {c.orderCode}
                        </span>
                      </div>
                      <div>
                        <p className="font-bold text-dairy-dark truncate">{c.retailerName}</p>
                        <p className="text-[11px] text-muted-foreground flex items-center gap-1 mt-0.5 truncate">
                          <MapPin className="h-3 w-3 shrink-0" />
                          <span>{c.area}</span>
                        </p>
                      </div>
                      <div className="text-[11px] text-muted-foreground flex items-center justify-between pt-1 border-t border-dairy-subtle/60">
                        <span>{c.cratesCount} Crates · ₹{c.orderTotal.toFixed(0)}</span>
                        <span>{c.driverName || "Unassigned"}</span>
                      </div>
                      {canAssign && c.deliveryStatus === "NOT_ASSIGNED" && (
                        <button
                          type="button"
                          onClick={(e) => {
                            e.stopPropagation();
                            setAssigningConsignment(c);
                          }}
                          className="w-full py-1.5 rounded-lg bg-primary text-white font-bold text-[11px] hover:bg-primary-container"
                        >
                          Assign Van Driver
                        </button>
                      )}
                    </div>
                  );
                })}
              </div>
            </div>
          ))}
        </div>
      ) : (
        <div className="bg-white rounded-2xl border border-dairy-subtle shadow-xs overflow-hidden">
          <div className="overflow-x-auto">
            <table className="w-full text-left border-collapse text-xs">
              <thead>
                <tr className="bg-dairy-surface-low text-muted-foreground uppercase text-[10px] font-bold tracking-wider border-b border-dairy-subtle">
                  <th className="py-3 px-4">Delivery / Order</th>
                  <th className="py-3 px-4">Retailer</th>
                  <th className="py-3 px-4">Driver &amp; Van</th>
                  <th className="py-3 px-4">Status</th>
                  <th className="py-3 px-4">Updated</th>
                  <th className="py-3 px-4 text-right">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-dairy-subtle">
                {consignments.map((c) => {
                  const canAssign = deliveriesService.canRoleAssignDriver(
                    role,
                    c.orderStatus,
                    c.deliveryStatus
                  );
                  return (
                    <tr
                      key={c.deliveryId}
                      onClick={() => openDrawer(c)}
                      className="hover:bg-dairy-surface-low/50 cursor-pointer"
                    >
                      <td className="py-3 px-4">
                        <div className="font-mono font-bold text-primary">{c.id}</div>
                        <div className="text-[11px] text-secondary font-mono">{c.orderCode}</div>
                      </td>
                      <td className="py-3 px-4">
                        <div className="font-bold text-dairy-dark">{c.retailerName}</div>
                        <div className="text-[11px] text-muted-foreground">
                          {c.retailerPhone} · {c.area}
                        </div>
                      </td>
                      <td className="py-3 px-4">
                        <div className="font-semibold text-dairy-dark">
                          {c.driverName || "Unassigned"}
                        </div>
                        <div className="text-[11px] text-muted-foreground">
                          {c.driverPhone ? `${c.driverPhone} · ` : ""}
                          {c.commonVanInfo}
                        </div>
                      </td>
                      <td className="py-3 px-4">
                        <span className="px-2.5 py-0.5 rounded-full text-[10px] font-bold bg-dairy-surface border border-dairy-subtle">
                          {c.deliveryStatus}
                        </span>
                      </td>
                      <td className="py-3 px-4 text-[11px] text-muted-foreground">
                        {c.updatedAtFormatted || c.createdAtFormatted}
                      </td>
                      <td
                        className="py-3 px-4 text-right space-x-2"
                        onClick={(e) => e.stopPropagation()}
                      >
                        {canAssign && (
                          <button
                            onClick={() => setAssigningConsignment(c)}
                            className="px-2.5 py-1 rounded-lg bg-secondary/10 text-secondary font-bold text-[11px] hover:bg-secondary/20"
                          >
                            {c.driverName ? "Reassign" : "Assign"}
                          </button>
                        )}
                        <button
                          onClick={() => openDrawer(c)}
                          className="px-2.5 py-1 rounded-lg bg-primary/10 text-primary font-bold text-[11px] hover:bg-primary/20"
                        >
                          Manage
                        </button>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* Server-side Pagination */}
      <div className="flex items-center justify-between text-xs text-muted-foreground">
        <div>
          Showing <strong className="text-dairy-dark">{consignments.length}</strong> of{" "}
          <strong className="text-dairy-dark">{totalCount}</strong> deliveries
        </div>
        <div className="flex items-center gap-1.5">
          <button
            onClick={() => setCurrentPage((p) => Math.max(1, p - 1))}
            disabled={currentPage === 1}
            className="p-1.5 rounded-lg border border-dairy-subtle bg-white disabled:opacity-40"
          >
            <ChevronLeft className="h-4 w-4" />
          </button>
          <span className="px-3 py-1 rounded-lg bg-primary text-white font-bold">
            Page {currentPage} of {totalPages}
          </span>
          <button
            onClick={() => setCurrentPage((p) => Math.min(totalPages, p + 1))}
            disabled={currentPage === totalPages}
            className="p-1.5 rounded-lg border border-dairy-subtle bg-white disabled:opacity-40"
          >
            <ChevronRight className="h-4 w-4" />
          </button>
        </div>
      </div>

      {/* Delivery Update Drawer */}
      <DeliveryUpdateDrawer
        consignment={selectedConsignment}
        isOpen={!!selectedConsignment}
        onClose={() => setSelectedConsignment(null)}
        permittedStatuses={
          selectedConsignment
            ? deliveriesService.getPermittedNextStatuses(
                role,
                selectedConsignment.deliveryStatus,
                Boolean(selectedConsignment.driverName)
              )
            : []
        }
        history={selectedHistory}
        adminName={user.name || "Admin Staff"}
        isMutating={isMutating}
        onConfirmUpdate={handleConfirmDeliveryUpdate}
      />

      {/* Driver Assignment Modal */}
      {assigningConsignment && (
        <DeliveryAssignModal
          order={toModalOrder(assigningConsignment)}
          isOpen={!!assigningConsignment}
          onClose={() => setAssigningConsignment(null)}
          onAssign={handleAssignDriver}
        />
      )}
    </div>
  );
}
