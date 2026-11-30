import { getMockOrders } from "./admin-orders-repo";
import { getMockPayments } from "./admin-billing-repo";
import { getMockRetailers } from "./admin-retailers";

export interface DashboardMetricsData {
  // Operational Pipeline
  ordersToday: number;
  ordersTodayDeltaPercent: number;
  awaitingActionCount: number;
  processingCount: number;
  deliveriesDueCount: number;
  deliveriesDueRoutes: number;
  deliveredCount: number;
  deliveredReturnRatio: string;
  activeRetailersCount: number;
  activeRetailersNewCount: number;

  // Financial Separation (Rule 4.3 & 4.4)
  totalOrderValue: number;
  orderValueDescription: string;
  avgBasketValue: number;

  paymentsCollected: number;
  paymentsCollectedPercent: number;
  onlineCollected: number;
  codCollected: number;

  pendingPayments: number;
  codPendingOrdersCount: number;
  onlineVerifyingOrdersCount: number;
}

export function getLiveDashboardMetrics(
  dateRangeLabel: string = "Today · 29 Oct 2026"
): DashboardMetricsData {
  const allOrders = getMockOrders();
  const allPayments = getMockPayments();
  const retailers = getMockRetailers();

  const lower = dateRangeLabel.toLowerCase();
  const filteredOrders = allOrders.filter((o) => {
    if (lower.includes("today")) {
      return o.dateKey === "today" || !o.dateKey || o.orderDate.toLowerCase().includes("today");
    }
    if (lower.includes("yesterday")) {
      return o.dateKey === "yesterday" || o.orderDate.toLowerCase().includes("yesterday");
    }
    return true;
  });

  const orderIds = new Set(filteredOrders.map((o) => o.id));
  const filteredPayments = allPayments.filter((p) => orderIds.has(p.orderId));

  const activeNonCancelled = filteredOrders.filter((o) => o.orderStatus !== "CANCELLED");
  const awaitingActionCount = filteredOrders.filter((o) => o.orderStatus === "PLACED").length;
  const processingCount = filteredOrders.filter(
    (o) =>
      o.orderStatus === "CONFIRMED" ||
      o.orderStatus === "PROCESSING" ||
      o.orderStatus === "READY_FOR_DELIVERY"
  ).length;
  const deliveriesDueCount = filteredOrders.filter(
    (o) =>
      o.orderStatus !== "CANCELLED" &&
      o.deliveryStatus !== "DELIVERED" &&
      o.deliveryStatus !== "RETURNED"
  ).length;
  const deliveredCount = filteredOrders.filter(
    (o) => o.orderStatus === "DELIVERED" || o.deliveryStatus === "DELIVERED"
  ).length;

  const activeRetailersCount = retailers.filter((r) => r.status === "APPROVED").length;
  const waitingRetailersCount = retailers.filter((r) => r.status === "WAITING_APPROVAL").length;

  const totalOrderValue = activeNonCancelled.reduce(
    (sum, o) => sum + (o.totalPayable || 0),
    0
  );
  const avgBasketValue =
    activeNonCancelled.length > 0
      ? Math.round(totalOrderValue / activeNonCancelled.length)
      : 0;

  const paidPayments = filteredPayments.filter((p) => p.paymentStatus === "PAID");
  const onlineCollected = paidPayments
    .filter((p) => p.paymentMethod === "ONLINE" || p.paymentMethod === "UPI")
    .reduce((sum, p) => sum + p.amount, 0);
  const codCollected = paidPayments
    .filter((p) => p.paymentMethod === "COD" || p.paymentMethod === "BANK_TRANSFER")
    .reduce((sum, p) => sum + p.amount, 0);
  const paymentsCollected = onlineCollected + codCollected;

  const paymentsCollectedPercent =
    totalOrderValue > 0
      ? Math.round((paymentsCollected / totalOrderValue) * 1000) / 10
      : 0;

  const pendingPaymentsList = filteredPayments.filter(
    (p) => p.paymentStatus === "PENDING" || p.paymentStatus === "PARTIALLY_PAID"
  );
  const processingPaymentsList = filteredPayments.filter(
    (p) => p.paymentStatus === "PROCESSING"
  );

  const pendingPayments =
    pendingPaymentsList.reduce((sum, p) => sum + p.amount, 0) +
    processingPaymentsList.reduce((sum, p) => sum + p.amount, 0);

  return {
    ordersToday: filteredOrders.length,
    ordersTodayDeltaPercent: 12,
    awaitingActionCount,
    processingCount,
    deliveriesDueCount,
    deliveriesDueRoutes: Math.max(1, new Set(filteredOrders.map((o) => o.retailerArea)).size),
    deliveredCount,
    deliveredReturnRatio: `${deliveredCount}/${activeNonCancelled.length || 1} drops done`,
    activeRetailersCount,
    activeRetailersNewCount: waitingRetailersCount,
    totalOrderValue,
    orderValueDescription: `Non-GST Farm Milk & Dairy Orders (${activeNonCancelled.length} orders)`,
    avgBasketValue,
    paymentsCollected,
    paymentsCollectedPercent,
    onlineCollected,
    codCollected,
    pendingPayments,
    codPendingOrdersCount: pendingPaymentsList.length,
    onlineVerifyingOrdersCount: processingPaymentsList.length,
  };
}

export const MOCK_DASHBOARD_METRICS: DashboardMetricsData = {
  ordersToday: 11,
  ordersTodayDeltaPercent: 12,
  awaitingActionCount: 2,
  processingCount: 4,
  deliveriesDueCount: 6,
  deliveriesDueRoutes: 5,
  deliveredCount: 4,
  deliveredReturnRatio: "100% crates returned",
  activeRetailersCount: 7,
  activeRetailersNewCount: 1,
  totalOrderValue: 26398,
  orderValueDescription: "Non-GST Farm Milk & Dairy Orders",
  avgBasketValue: 2640,
  paymentsCollected: 12050,
  paymentsCollectedPercent: 45.6,
  onlineCollected: 9500,
  codCollected: 2550,
  pendingPayments: 10948,
  codPendingOrdersCount: 3,
  onlineVerifyingOrdersCount: 1,
};
