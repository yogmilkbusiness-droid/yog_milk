"use client";

import { useState, useMemo, useEffect, useCallback } from "react";
import {
  Search,
  Download,
  CheckCircle2,
  Truck,
  Eye,
  ChevronRight,
  ChevronLeft,
  Package,
  X,
  RefreshCw,
  AlertCircle,
} from "lucide-react";
import { useAdminAuth } from "@/components/auth/AuthContext";
import { Order, OrderStatus, DeliveryStatus, PaymentStatus } from "@/lib/contracts/order";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import { OrderTabCounts } from "@/lib/repositories/orders-repository";
import { OrdersService } from "@/lib/services/orders-service";
import { OrderDetailStatusDialog } from "@/components/features/orders/OrderDetailStatusDialog";
import { downloadCsvFile } from "@/lib/mock/store-sync";
import { cn } from "@/lib/utils";

const STATUS_TAB_MAP: Record<string, OrderStatus | "all"> = {
  all: "all",
  placed: "PLACED",
  confirmed: "CONFIRMED",
  processing: "PROCESSING",
  ready: "READY_FOR_DELIVERY",
  out: "OUT_FOR_DELIVERY",
  delivered: "DELIVERED",
  cancelled: "CANCELLED",
  failed: "DELIVERY_FAILED",
};

const EMPTY_COUNTS: OrderTabCounts = {
  all: 0,
  placed: 0,
  confirmed: 0,
  processing: 0,
  ready: 0,
  out: 0,
  delivered: 0,
  cancelled: 0,
  failed: 0,
};

export default function OrdersPage() {
  const { role } = useAdminAuth();
  const supabase = useMemo(() => createSupabaseBrowserClient(), []);
  const ordersService = useMemo(() => new OrdersService(supabase), [supabase]);

  const [orders, setOrders] = useState<Order[]>([]);
  const [totalCount, setTotalCount] = useState(0);
  const [tabCounts, setTabCounts] = useState<OrderTabCounts>(EMPTY_COUNTS);
  const [isLoading, setIsLoading] = useState(true);
  const [isMutating, setIsMutating] = useState(false);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);

  // Search, Filters & Sorting
  const [searchQuery, setSearchQuery] = useState("");
  const [statusTab, setStatusTab] = useState<string>("all");
  const [paymentFilter, setPaymentFilter] = useState<string>("all");
  const [deliveryFilter, setDeliveryFilter] = useState<string>("all");
  const [dateFilter, setDateFilter] = useState<"all" | "today" | "yesterday">("all");
  const [sortOrder, setSortOrder] = useState<"newest" | "oldest" | "amount_desc" | "amount_asc">("newest");

  // Server-side Pagination
  const [currentPage, setCurrentPage] = useState(1);
  const pageSize = 8;

  // Selected Order for Modal Dialog
  const [selectedOrder, setSelectedOrder] = useState<Order | null>(null);

  // Toast feedback
  const [toastMessage, setToastMessage] = useState<string | null>(null);

  const showToast = useCallback((msg: string) => {
    setToastMessage(msg);
    setTimeout(() => {
      setToastMessage(null);
    }, 3500);
  }, []);

  const fetchOrders = useCallback(async () => {
    setIsLoading(true);
    setErrorMessage(null);
    try {
      const result = await ordersService.listOrders({
        page: currentPage,
        pageSize,
        search: searchQuery,
        status: STATUS_TAB_MAP[statusTab] ?? "all",
        paymentStatus: paymentFilter as PaymentStatus | "all",
        deliveryStatus: deliveryFilter as DeliveryStatus | "all",
        dateFilter,
        sortOrder,
      });
      setOrders(result.orders);
      setTotalCount(result.totalCount);
      setTabCounts(result.tabCounts);
    } catch (err) {
      setErrorMessage(
        err instanceof Error ? err.message : "Unable to load orders from Supabase."
      );
    } finally {
      setIsLoading(false);
    }
  }, [
    ordersService,
    currentPage,
    pageSize,
    searchQuery,
    statusTab,
    paymentFilter,
    deliveryFilter,
    dateFilter,
    sortOrder,
  ]);

  const openOrderDetail = useCallback(
    async (idOrCode: string, fallbackOrder?: Order) => {
      if (fallbackOrder) {
        setSelectedOrder(fallbackOrder);
      }
      try {
        const detailed = await ordersService.getOrderDetails(idOrCode);
        if (detailed) {
          setSelectedOrder(detailed);
        }
      } catch (err) {
        showToast(
          err instanceof Error ? err.message : "Could not load full order timeline."
        );
      }
    },
    [ordersService, showToast]
  );

  useEffect(() => {
    fetchOrders();
  }, [fetchOrders]);

  useEffect(() => {
    if (typeof window !== "undefined") {
      const paramId = new URLSearchParams(window.location.search).get("id");
      if (paramId) {
        openOrderDetail(paramId);
      }
    }
  }, [openOrderDetail]);

  useEffect(() => {
    const unsubscribe = ordersService.subscribeToOrders(() => {
      fetchOrders();
    });
    return unsubscribe;
  }, [ordersService, fetchOrders]);

  useEffect(() => {
    setCurrentPage(1);
  }, [searchQuery, statusTab, paymentFilter, deliveryFilter, dateFilter, sortOrder]);

  const totalPages = Math.max(1, Math.ceil(totalCount / pageSize));

  const handleUpdateOrderStatus = async (
    orderId: string,
    newStatus: OrderStatus,
    reason?: string
  ) => {
    setIsMutating(true);
    try {
      if (newStatus === "CANCELLED") {
        await ordersService.cancelOrder(orderId, reason ?? "Cancelled by administrator");
      } else {
        await ordersService.advanceOrderStatus(orderId, newStatus, reason);
      }
      await fetchOrders();
      await openOrderDetail(orderId);
      showToast(`Order updated to ${newStatus.replace(/_/g, " ")}.`);
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : "This order status change is not allowed."
      );
    } finally {
      setIsMutating(false);
    }
  };

  const handleUpdateDeliveryStatus = () => {
    showToast("Delivery status transitions are managed in Delivery Dispatch (YM-012).");
  };

  const exportCsv = () => {
    downloadCsvFile(
      `yog_milk_orders_${new Date().toISOString().slice(0, 10)}.csv`,
      [
        "Order Code",
        "Date",
        "Shop Name",
        "Shop Phone",
        "Area",
        "Order Status",
        "Payment Status",
        "Payment Method",
        "Delivery Status",
        "Driver Name",
        "Driver Phone",
        "Total Amount (Non-GST)",
      ],
      orders.map((o) => [
        o.orderCode,
        o.orderDate,
        o.retailerBusinessName,
        o.retailerPhone,
        o.retailerArea,
        o.orderStatus,
        o.paymentStatus,
        o.paymentMethod,
        o.deliveryStatus,
        o.deliveryDriverName || "",
        o.deliveryDriverPhone || "",
        o.totalPayable.toFixed(2),
      ])
    );
    showToast(`Downloaded CSV with ${orders.length} orders from current view.`);
  };

  const clearAllFilters = () => {
    setSearchQuery("");
    setStatusTab("all");
    setPaymentFilter("all");
    setDeliveryFilter("all");
    setDateFilter("all");
    setSortOrder("newest");
  };

  const hasActiveFilters =
    searchQuery.trim() !== "" ||
    statusTab !== "all" ||
    paymentFilter !== "all" ||
    deliveryFilter !== "all" ||
    dateFilter !== "all";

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
            <span className="text-primary font-semibold">Orders Management</span>
          </div>
          <h1 className="font-serif text-2xl md:text-3xl font-bold text-primary tracking-tight">
            Live Orders Management
          </h1>
          <p className="text-xs text-muted-foreground mt-0.5">
            Track daily dairy orders, payment status, and preparation milestones.
          </p>
        </div>

        <div className="flex items-center flex-wrap gap-2.5 shrink-0">
          <button
            onClick={() => fetchOrders()}
            disabled={isLoading}
            className="flex items-center gap-2 px-3.5 py-2 rounded-xl border border-dairy-subtle bg-white hover:bg-dairy-surface-low text-dairy-dark text-xs font-semibold shadow-2xs transition-all disabled:opacity-50"
          >
            <RefreshCw className={cn("h-4 w-4 text-muted-foreground", isLoading && "animate-spin")} />
            <span>Refresh</span>
          </button>
          <button
            onClick={exportCsv}
            className="flex items-center gap-2 px-3.5 py-2 rounded-xl border border-dairy-subtle bg-white hover:bg-dairy-surface-low text-dairy-dark text-xs font-semibold shadow-2xs transition-all"
          >
            <Download className="h-4 w-4 text-muted-foreground" />
            <span>Export Orders (CSV)</span>
          </button>
        </div>
      </div>

      {/* Error Banner */}
      {errorMessage && (
        <div className="flex items-center justify-between gap-3 p-4 rounded-2xl bg-red-50 border border-red-200 text-red-900 text-xs">
          <div className="flex items-center gap-2">
            <AlertCircle className="h-4 w-4 text-red-600 shrink-0" />
            <span className="font-semibold">{errorMessage}</span>
          </div>
          <button
            onClick={() => fetchOrders()}
            className="px-3 py-1.5 rounded-lg bg-red-600 text-white font-bold hover:bg-red-700"
          >
            Retry
          </button>
        </div>
      )}

      {/* Status Filter Tabs */}
      <div className="flex items-center justify-between border-b border-dairy-subtle pb-2 overflow-x-auto gap-3">
        <div className="flex items-center gap-1.5 shrink-0 overflow-x-auto py-1">
          {[
            { id: "all", label: "All Orders", count: tabCounts.all },
            { id: "placed", label: "Placed", count: tabCounts.placed },
            { id: "confirmed", label: "Confirmed", count: tabCounts.confirmed },
            { id: "processing", label: "Processing", count: tabCounts.processing },
            { id: "ready", label: "Ready for Delivery", count: tabCounts.ready },
            { id: "out", label: "Out for Delivery", count: tabCounts.out },
            { id: "delivered", label: "Delivered", count: tabCounts.delivered },
            { id: "cancelled", label: "Cancelled", count: tabCounts.cancelled },
            { id: "failed", label: "Exceptions", count: tabCounts.failed },
          ].map((tab) => {
            const isActive = statusTab === tab.id;
            return (
              <button
                key={tab.id}
                onClick={() => setStatusTab(tab.id)}
                className={cn(
                  "px-3 py-1.5 rounded-xl text-xs font-bold transition-all flex items-center gap-1.5 shrink-0",
                  isActive
                    ? "bg-primary text-white shadow-2xs"
                    : "text-muted-foreground hover:text-dairy-dark hover:bg-dairy-surface-low"
                )}
              >
                <span>{tab.label}</span>
                <span
                  className={cn(
                    "px-1.5 py-0.2 rounded-full text-[10px] font-mono",
                    isActive ? "bg-white/20 text-white" : "bg-dairy-surface text-muted-foreground"
                  )}
                >
                  {tab.count}
                </span>
              </button>
            );
          })}
        </div>
      </div>

      {/* Filter Controls Bar */}
      <div className="bg-white p-3.5 rounded-2xl border border-dairy-subtle shadow-xs space-y-3">
        <div className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-12 gap-3 items-center text-xs">
          <div className="md:col-span-4 relative">
            <Search className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
            <input
              type="text"
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              placeholder="Search order code (YM-...), shop name, phone, area..."
              className="w-full pl-9 pr-3 py-2 bg-dairy-surface-low/50 border border-dairy-subtle rounded-xl text-xs text-dairy-dark placeholder:text-muted-foreground focus:outline-none focus:ring-1 focus:ring-primary"
            />
          </div>

          <div className="md:col-span-2">
            <select
              value={dateFilter}
              onChange={(e) => setDateFilter(e.target.value as "all" | "today" | "yesterday")}
              className="w-full px-3 py-2 bg-dairy-surface-low/50 border border-dairy-subtle rounded-xl text-xs font-semibold text-dairy-dark focus:outline-none focus:ring-1 focus:ring-primary cursor-pointer"
            >
              <option value="all">Date: All Runs</option>
              <option value="today">Today&apos;s Dawn Run</option>
              <option value="yesterday">Yesterday&apos;s Run</option>
            </select>
          </div>

          <div className="md:col-span-2">
            <select
              value={paymentFilter}
              onChange={(e) => setPaymentFilter(e.target.value)}
              className="w-full px-3 py-2 bg-dairy-surface-low/50 border border-dairy-subtle rounded-xl text-xs font-semibold text-dairy-dark focus:outline-none focus:ring-1 focus:ring-primary cursor-pointer"
            >
              <option value="all">Payment: All</option>
              <option value="PAID">PAID</option>
              <option value="PENDING">PENDING</option>
              <option value="PROCESSING">PROCESSING</option>
              <option value="REFUNDED">REFUNDED</option>
            </select>
          </div>

          <div className="md:col-span-2">
            <select
              value={deliveryFilter}
              onChange={(e) => setDeliveryFilter(e.target.value)}
              className="w-full px-3 py-2 bg-dairy-surface-low/50 border border-dairy-subtle rounded-xl text-xs font-semibold text-dairy-dark focus:outline-none focus:ring-1 focus:ring-primary cursor-pointer"
            >
              <option value="all">Delivery: All</option>
              <option value="NOT_ASSIGNED">Not Assigned</option>
              <option value="ASSIGNED">Assigned</option>
              <option value="PICKED_UP">Picked Up</option>
              <option value="OUT_FOR_DELIVERY">Out for Delivery</option>
              <option value="DELIVERED">Delivered</option>
              <option value="DELIVERY_FAILED">Failed</option>
            </select>
          </div>

          <div className="md:col-span-2">
            <select
              value={sortOrder}
              onChange={(e) =>
                setSortOrder(
                  e.target.value as "newest" | "oldest" | "amount_desc" | "amount_asc"
                )
              }
              className="w-full px-3 py-2 bg-dairy-surface-low/50 border border-dairy-subtle rounded-xl text-xs font-semibold text-dairy-dark focus:outline-none focus:ring-1 focus:ring-primary cursor-pointer"
            >
              <option value="newest">Sort: Newest</option>
              <option value="oldest">Sort: Oldest</option>
              <option value="amount_desc">Amount: High-Low</option>
              <option value="amount_asc">Amount: Low-High</option>
            </select>
          </div>
        </div>

        {hasActiveFilters && (
          <div className="flex items-center justify-between pt-2 border-t border-dairy-subtle/60 text-xs">
            <div className="flex items-center gap-2 flex-wrap">
              <span className="text-[11px] text-muted-foreground font-semibold">Active filters:</span>
              {statusTab !== "all" && (
                <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-lg bg-dairy-surface border border-dairy-subtle text-primary text-[11px] font-bold">
                  Status: {statusTab.toUpperCase()}
                  <button onClick={() => setStatusTab("all")} className="hover:text-red-600">
                    <X className="h-3 w-3" />
                  </button>
                </span>
              )}
              {paymentFilter !== "all" && (
                <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-lg bg-dairy-surface border border-dairy-subtle text-primary text-[11px] font-bold">
                  Payment: {paymentFilter}
                  <button onClick={() => setPaymentFilter("all")} className="hover:text-red-600">
                    <X className="h-3 w-3" />
                  </button>
                </span>
              )}
              {deliveryFilter !== "all" && (
                <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-lg bg-dairy-surface border border-dairy-subtle text-primary text-[11px] font-bold">
                  Delivery: {deliveryFilter}
                  <button onClick={() => setDeliveryFilter("all")} className="hover:text-red-600">
                    <X className="h-3 w-3" />
                  </button>
                </span>
              )}
              {dateFilter !== "all" && (
                <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-lg bg-dairy-surface border border-dairy-subtle text-primary text-[11px] font-bold">
                  Date: {dateFilter}
                  <button onClick={() => setDateFilter("all")} className="hover:text-red-600">
                    <X className="h-3 w-3" />
                  </button>
                </span>
              )}
            </div>
            <button
              onClick={clearAllFilters}
              className="text-primary font-bold hover:underline text-[11px]"
            >
              Reset All Filters
            </button>
          </div>
        )}
      </div>

      {/* Main Orders Table Card */}
      <div className="bg-white rounded-2xl border border-dairy-subtle shadow-xs overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full text-left border-collapse text-xs">
            <thead>
              <tr className="bg-dairy-surface-low text-muted-foreground uppercase text-[10px] font-bold tracking-wider border-b border-dairy-subtle">
                <th className="py-3 px-6">Order Code &amp; Time</th>
                <th className="py-3 px-4">Retailer Outlet</th>
                <th className="py-3 px-4">Allocated Items</th>
                <th className="py-3 px-4">Amount</th>
                <th className="py-3 px-4">Order Status</th>
                <th className="py-3 px-4">Payment</th>
                <th className="py-3 px-4">Delivery Dispatch</th>
                <th className="py-3 px-6 text-right">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-dairy-subtle">
              {isLoading ? (
                Array.from({ length: 4 }).map((_, idx) => (
                  <tr key={idx}>
                    <td colSpan={8} className="py-4 px-6">
                      <div className="h-8 rounded-lg bg-dairy-surface-low animate-pulse" />
                    </td>
                  </tr>
                ))
              ) : orders.length === 0 ? (
                <tr>
                  <td colSpan={8} className="py-12 text-center text-muted-foreground">
                    <Package className="h-10 w-10 text-muted-foreground/40 mx-auto mb-2" />
                    <p className="font-semibold text-dairy-dark text-sm">No orders found</p>
                    <p className="text-xs text-muted-foreground mt-0.5">
                      Try clearing search queries or expanding status filters.
                    </p>
                  </td>
                </tr>
              ) : (
                orders.map((order) => {
                  const itemsSummary = order.items
                    .map((it) => `${it.productName} (${it.quantity})`)
                    .join(", ");
                  const totalUnits = order.items.reduce((acc, it) => acc + it.quantity, 0);

                  return (
                    <tr
                      key={order.id}
                      onClick={() => openOrderDetail(order.id, order)}
                      className={cn(
                        "hover:bg-dairy-surface-low/60 transition-colors cursor-pointer group",
                        order.orderStatus === "DELIVERY_FAILED" && "bg-red-50/20",
                        order.orderStatus === "CANCELLED" && "bg-zinc-50 opacity-75"
                      )}
                    >
                      <td className="py-3.5 px-6">
                        <div className="font-mono font-bold text-primary group-hover:underline">
                          {order.orderCode}
                        </div>
                        <div className="text-[11px] text-muted-foreground mt-0.5">
                          {order.orderDate}
                        </div>
                        {order.consignmentId && (
                          <div className="text-[9px] font-mono text-secondary font-bold">
                            {order.consignmentId}
                          </div>
                        )}
                      </td>

                      <td className="py-3.5 px-4">
                        <div className="font-bold text-dairy-dark">{order.retailerBusinessName}</div>
                        <div className="text-[11px] text-muted-foreground">{order.retailerArea}</div>
                      </td>

                      <td className="py-3.5 px-4 max-w-xs">
                        <div className="truncate font-medium text-dairy-dark text-[11px]">
                          {itemsSummary || "—"}
                        </div>
                        <div className="text-[10px] text-muted-foreground">
                          {totalUnits} Units · {order.crateCount || 1} Crates
                        </div>
                      </td>

                      <td className="py-3.5 px-4 font-mono">
                        <div className="font-bold text-dairy-dark">
                          ₹{order.totalPayable.toFixed(2)}
                        </div>
                        <div className="text-[10px] text-muted-foreground font-sans">
                          {order.paymentMethod === "COD" ? "COD" : "Online"}
                        </div>
                      </td>

                      <td className="py-3.5 px-4">
                        <span
                          className={cn(
                            "inline-flex items-center px-2.5 py-0.5 rounded-full text-[10px] font-bold",
                            order.orderStatus === "DELIVERED" && "bg-emerald-100 text-emerald-800",
                            order.orderStatus === "OUT_FOR_DELIVERY" && "bg-indigo-100 text-indigo-800",
                            order.orderStatus === "READY_FOR_DELIVERY" && "bg-amber-100 text-amber-800",
                            order.orderStatus === "PROCESSING" && "bg-blue-100 text-blue-800",
                            order.orderStatus === "CONFIRMED" && "bg-blue-50 text-blue-900",
                            order.orderStatus === "PLACED" && "bg-zinc-100 text-zinc-700",
                            order.orderStatus === "CANCELLED" && "bg-red-100 text-red-800",
                            order.orderStatus === "DELIVERY_FAILED" && "bg-red-100 text-red-800"
                          )}
                        >
                          ● {order.orderStatus}
                        </span>
                      </td>

                      <td className="py-3.5 px-4">
                        <span
                          className={cn(
                            "inline-flex items-center px-2.5 py-0.5 rounded-full text-[10px] font-bold",
                            order.paymentStatus === "PAID"
                              ? "bg-emerald-50 text-emerald-700 border border-emerald-200"
                              : "bg-amber-50 text-amber-800 border border-amber-200"
                          )}
                        >
                          {order.paymentStatus === "PAID" ? "✓ Paid" : `⏳ ${order.paymentStatus}`}
                        </span>
                      </td>

                      <td className="py-3.5 px-4">
                        <div>
                          <span
                            className={cn(
                              "inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[10px] font-bold",
                              order.deliveryStatus === "DELIVERED" && "bg-emerald-50 text-emerald-800",
                              order.deliveryStatus === "OUT_FOR_DELIVERY" && "bg-indigo-50 text-indigo-900",
                              order.deliveryStatus === "PICKED_UP" && "bg-indigo-50 text-indigo-900",
                              order.deliveryStatus === "ASSIGNED" && "bg-blue-50 text-blue-900",
                              order.deliveryStatus === "NOT_ASSIGNED" && "bg-zinc-100 text-zinc-700",
                              order.deliveryStatus === "DELIVERY_FAILED" && "bg-red-100 text-red-800"
                            )}
                          >
                            <Truck className="h-3 w-3" />
                            <span>{order.deliveryStatus}</span>
                          </span>
                          {order.deliveryDriverName && (
                            <div className="text-[10px] text-muted-foreground mt-0.5 truncate">
                              {order.deliveryDriverName}
                            </div>
                          )}
                        </div>
                      </td>

                      <td className="py-3.5 px-6 text-right" onClick={(e) => e.stopPropagation()}>
                        <div className="flex items-center justify-end gap-1.5">
                          <button
                            onClick={() => openOrderDetail(order.id, order)}
                            className="p-1.5 rounded-lg text-primary hover:bg-primary/10 transition-colors"
                            title="View Full Detail & Status"
                          >
                            <Eye className="h-4 w-4" />
                          </button>
                        </div>
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>

        {/* Server-Side Pagination Footer */}
        <div className="px-6 py-4 border-t border-dairy-subtle flex flex-col sm:flex-row items-center justify-between gap-3 bg-white text-xs text-muted-foreground">
          <div>
            Showing <strong className="text-dairy-dark">{orders.length}</strong> of{" "}
            <strong className="text-dairy-dark">{totalCount}</strong> daily consignment orders
          </div>

          <div className="flex items-center gap-1.5">
            <button
              onClick={() => setCurrentPage((p) => Math.max(1, p - 1))}
              disabled={currentPage === 1}
              className="p-1.5 rounded-lg border border-dairy-subtle text-dairy-dark hover:bg-dairy-surface-low disabled:opacity-40 disabled:cursor-not-allowed transition-colors"
              title="Previous Page"
            >
              <ChevronLeft className="h-4 w-4" />
            </button>

            <span className="px-3 py-1 rounded-lg bg-primary text-white font-bold text-xs">
              Page {currentPage} of {totalPages}
            </span>

            <button
              onClick={() => setCurrentPage((p) => Math.min(totalPages, p + 1))}
              disabled={currentPage === totalPages}
              className="p-1.5 rounded-lg border border-dairy-subtle text-dairy-dark hover:bg-dairy-surface-low disabled:opacity-40 disabled:cursor-not-allowed transition-colors"
              title="Next Page"
            >
              <ChevronRight className="h-4 w-4" />
            </button>
          </div>
        </div>
      </div>

      {/* Detail & Status Modal */}
      {selectedOrder && (
        <OrderDetailStatusDialog
          order={selectedOrder}
          isOpen={!!selectedOrder}
          onClose={() => setSelectedOrder(null)}
          onUpdateOrderStatus={handleUpdateOrderStatus}
          onUpdateDeliveryStatus={handleUpdateDeliveryStatus}
          canTransition={(fromStatus, toStatus) =>
            ordersService.canRolePerformTransition(role, fromStatus, toStatus)
          }
          isMutating={isMutating}
        />
      )}
    </div>
  );
}
