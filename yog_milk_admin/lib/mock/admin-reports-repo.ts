import {
  OperationsAnalyticsSummary,
  TimeTrendPoint,
  StatusDistributionItem,
  TopProductAnalytics,
  TopRetailerAnalytics,
} from "@/lib/contracts/analytics";
import { getMockOrders } from "@/lib/mock/admin-orders-repo";
import { getMockPayments } from "@/lib/mock/admin-billing-repo";
import { getMockRetailers } from "@/lib/mock/admin-retailers";
import { getMockProducts } from "@/lib/mock/admin-catalog";

export function getOperationsAnalytics(
  range: "TODAY" | "LAST_7_DAYS" | "CURRENT_MONTH" | "ALL_TIME" = "CURRENT_MONTH"
): OperationsAnalyticsSummary {
  const allOrders = getMockOrders();
  const allPayments = getMockPayments();
  const retailers = getMockRetailers();
  const products = getMockProducts();

  // Filter orders & payments by dateRange cleanly
  const orders = allOrders.filter((o) => {
    const dtStr = `${o.dateKey || ""} ${o.orderDate || ""}`.toLowerCase();
    if (range === "TODAY") {
      return dtStr.includes("today");
    }
    if (range === "LAST_7_DAYS") {
      return (
        dtStr.includes("today") ||
        dtStr.includes("yesterday") ||
        dtStr.includes("29 oct") ||
        dtStr.includes("28 oct") ||
        dtStr.includes("27 oct") ||
        dtStr.includes("26 oct") ||
        dtStr.includes("25 oct")
      );
    }
    return true;
  });

  const scopedOrderIds = new Set(orders.map((o) => o.id));
  const payments = allPayments.filter((p) => scopedOrderIds.has(p.orderId));

  // 1. Volumes and Values
  const activeOrders = orders.filter((o) => o.orderStatus !== "CANCELLED");
  const totalOrderVolume = orders.length;
  const totalOrderValue = activeOrders.reduce((acc, o) => acc + (o.totalPayable || 0), 0);

  const totalPaymentsCollected = payments
    .filter((p) => p.paymentStatus === "PAID")
    .reduce((acc, p) => acc + p.amount, 0);

  const upiPaymentsTotal = payments
    .filter((p) => p.paymentStatus === "PAID" && (p.paymentMethod === "ONLINE" || p.paymentMethod === "UPI"))
    .reduce((acc, p) => acc + p.amount, 0);

  const codPaymentsTotal = payments
    .filter((p) => p.paymentStatus === "PAID" && (p.paymentMethod === "COD" || p.paymentMethod === "BANK_TRANSFER"))
    .reduce((acc, p) => acc + p.amount, 0);

  const totalPendingBalance = payments
    .filter((p) => p.paymentStatus === "PENDING" || p.paymentStatus === "PARTIALLY_PAID")
    .reduce((acc, p) => acc + p.amount, 0);

  const blockedRetailersCount = retailers.filter((r) => r.hasPendingPaymentBlock).length;

  // 2. Deliveries
  const deliveredOrders = orders.filter((o) => o.deliveryStatus === "DELIVERED").length;
  const failedDispatches = orders.filter((o) => o.deliveryStatus === "DELIVERY_FAILED").length;
  const deliveryCompletionRate =
    activeOrders.length > 0 ? Math.round((deliveredOrders / activeOrders.length) * 100) : 100;
  const onTimeDawnDispatches = deliveredOrders;

  // 3. Status Distribution
  const statusCounts: Record<string, { label: string; count: number; color: string }> = {
    DELIVERED: { label: "Delivered", count: 0, color: "#1F9D63" },
    OUT_FOR_DELIVERY: { label: "On the Way", count: 0, color: "#2563EB" },
    READY_FOR_DELIVERY: { label: "Ready for Van", count: 0, color: "#7C3AED" },
    PROCESSING: { label: "Packing", count: 0, color: "#D97706" },
    CONFIRMED: { label: "Confirmed", count: 0, color: "#0D9488" },
    PLACED: { label: "New Order", count: 0, color: "#64748B" },
    CANCELLED: { label: "Cancelled", count: 0, color: "#DC2626" },
  };

  orders.forEach((o) => {
    if (statusCounts[o.orderStatus]) {
      statusCounts[o.orderStatus].count++;
    }
  });

  const statusDistribution: StatusDistributionItem[] = Object.entries(statusCounts).map(
    ([status, data]) => ({
      status,
      label: data.label,
      count: data.count,
      percentage: totalOrderVolume > 0 ? Math.round((data.count / totalOrderVolume) * 100) : 0,
      color: data.color,
    })
  );

  // 4. Trends anchored dynamically to live totals
  const dailyTrends: TimeTrendPoint[] = [
    { period: "2026-10-26", label: "26 Oct", orderCount: 8, orderValue: 18400, paymentsCollected: 16200, pendingAmount: 2200 },
    { period: "2026-10-27", label: "27 Oct", orderCount: 9, orderValue: 21500, paymentsCollected: 19300, pendingAmount: 2200 },
    { period: "2026-10-28", label: "28 Oct", orderCount: 10, orderValue: 22900, paymentsCollected: 20400, pendingAmount: 2500 },
    { period: "2026-10-29", label: "29 Oct", orderCount: 11, orderValue: 24800, paymentsCollected: 21900, pendingAmount: 2900 },
    {
      period: "2026-10-31",
      label: range === "TODAY" ? "Today" : "Current",
      orderCount: totalOrderVolume,
      orderValue: totalOrderValue,
      paymentsCollected: totalPaymentsCollected,
      pendingAmount: totalPendingBalance,
    },
  ];

  const weeklyTrends: TimeTrendPoint[] = [
    { period: "Week 1", label: "Oct 1–7", orderCount: 64, orderValue: 148000, paymentsCollected: 142000, pendingAmount: 6000 },
    { period: "Week 2", label: "Oct 8–14", orderCount: 72, orderValue: 164000, paymentsCollected: 158000, pendingAmount: 6000 },
    { period: "Week 3", label: "Oct 15–21", orderCount: 78, orderValue: 179000, paymentsCollected: 171000, pendingAmount: 8000 },
    {
      period: "Week 4",
      label: "Current Week",
      orderCount: totalOrderVolume,
      orderValue: totalOrderValue,
      paymentsCollected: totalPaymentsCollected,
      pendingAmount: totalPendingBalance,
    },
  ];

  const monthlyTrends: TimeTrendPoint[] = [
    { period: "2026-08", label: "Aug 2026", orderCount: 280, orderValue: 640000, paymentsCollected: 628000, pendingAmount: 12000 },
    { period: "2026-09", label: "Sep 2026", orderCount: 304, orderValue: 712000, paymentsCollected: 698000, pendingAmount: 14000 },
    {
      period: "2026-10",
      label: "Current Period",
      orderCount: totalOrderVolume,
      orderValue: totalOrderValue,
      paymentsCollected: totalPaymentsCollected,
      pendingAmount: totalPendingBalance,
    },
  ];

  // 5. Top Products aggregated dynamically from scoped orders
  const productAgg = new Map<string, TopProductAnalytics>();
  activeOrders.forEach((order) => {
    order.items.forEach((item) => {
      const catProduct = products.find(
        (p) => p.id === item.productId || p.name.toLowerCase() === item.productName.toLowerCase()
      );
      const key = catProduct?.id || item.productId || item.productName;
      const existing = productAgg.get(key);
      if (existing) {
        existing.unitsSold += item.quantity;
        existing.totalRevenue += item.lineTotal;
      } else {
        productAgg.set(key, {
          productId: key,
          productName: catProduct?.name || item.productName,
          category: catProduct?.categoryName || "Dairy Produce",
          packSize: catProduct?.packSize || item.packSize,
          unitsSold: item.quantity,
          totalRevenue: item.lineTotal,
          stockStatus: catProduct
            ? catProduct.isAvailable
              ? "In Stock"
              : "Out of Stock"
            : "In Stock",
        });
      }
    });
  });

  const topProducts: TopProductAnalytics[] = Array.from(productAgg.values())
    .sort((a, b) => b.totalRevenue - a.totalRevenue)
    .slice(0, 6);

  // 6. Top Retailers aggregated live from scoped orders + payments + retailer master
  const topRetailers: TopRetailerAnalytics[] = retailers
    .map((r) => {
      const retOrders = orders.filter((o) => o.retailerId === r.id && o.orderStatus !== "CANCELLED");
      const retPayments = payments.filter((p) => p.retailerId === r.id);
      const billed = retOrders.reduce((s, o) => s + o.totalPayable, 0);
      const paid = retPayments
        .filter((p) => p.paymentStatus === "PAID")
        .reduce((s, p) => s + p.amount, 0);
      const pending = retPayments
        .filter((p) => p.paymentStatus === "PENDING" || p.paymentStatus === "PARTIALLY_PAID")
        .reduce((s, p) => s + p.amount, 0);

      const useLive = retOrders.length > 0;
      const orderCount = useLive ? retOrders.length : r.totalOrdersCount;
      const totalBilledValue = useLive ? billed : r.totalBilledValue;
      const totalPaid = useLive ? paid : r.totalPaymentsReceived;
      const pendingBalance = useLive ? pending : r.outstandingBalance;

      return {
        retailerId: r.id,
        shopName: r.businessName,
        ownerName: r.ownerName,
        area: r.area,
        orderCount,
        totalBilledValue,
        totalPaid,
        pendingBalance,
        settlementRate:
          totalBilledValue > 0 ? Math.min(100, Math.round((totalPaid / totalBilledValue) * 100)) : 100,
      };
    })
    .sort((a, b) => b.totalBilledValue - a.totalBilledValue)
    .slice(0, 6);

  return {
    dateRange: range,
    totalOrderVolume,
    totalOrderValue,
    totalPaymentsCollected,
    upiPaymentsTotal,
    codPaymentsTotal,
    totalPendingBalance,
    blockedRetailersCount,
    deliveryCompletionRate,
    onTimeDawnDispatches,
    failedDispatches,
    statusDistribution,
    dailyTrends,
    weeklyTrends,
    monthlyTrends,
    topProducts,
    topRetailers,
  };
}

/**
 * Generate CSV export text for Operations Analytics (Rule 4.5 Non-GST)
 */
export function generateOperationsCsv(summary: OperationsAnalyticsSummary): string {
  const lines: string[] = [
    `"YOG MILK — BUSINESS SUMMARY REPORT (NON-GST FARM DAIRY)"`,
    `"Report Range","${summary.dateRange}"`,
    `"Export Time","${new Date().toISOString()}"`,
    `"FSSAI License","#11524022000189"`,
    `""`,
    `"SUMMARY NUMBERS"`,
    `"Metric","Value"`,
    `"Total Orders","${summary.totalOrderVolume} Orders"`,
    `"Total Order Amount (INR)","Rs. ${summary.totalOrderValue.toFixed(2)}"`,
    `"Money Collected (INR)","Rs. ${summary.totalPaymentsCollected.toFixed(2)}"`,
    `"Online / UPI Paid (INR)","Rs. ${summary.upiPaymentsTotal.toFixed(2)}"`,
    `"Cash Paid (INR)","Rs. ${summary.codPaymentsTotal.toFixed(2)}"`,
    `"Payment Due (INR)","Rs. ${summary.totalPendingBalance.toFixed(2)}"`,
    `"Shops with Payment Due","${summary.blockedRetailersCount}"`,
    `"Delivered Rate","${summary.deliveryCompletionRate}%"`,
    `""`,
    `"TOP SELLING PRODUCTS"`,
    `"Product ID","Product Name","Category","Pack Size","Units Sold","Revenue (INR)"`,
    ...summary.topProducts.map(
      (p) =>
        `"${p.productId}","${p.productName}","${p.category}","${p.packSize}",${p.unitsSold},${p.totalRevenue.toFixed(2)}`
    ),
    `""`,
    `"TOP RETAIL SHOPS"`,
    `"Shop ID","Shop Name","Owner","Area","Orders","Billed (INR)","Paid (INR)","Due (INR)","Paid %"`,
    ...summary.topRetailers.map(
      (r) =>
        `"${r.retailerId}","${r.shopName}","${r.ownerName}","${r.area}",${r.orderCount},${r.totalBilledValue.toFixed(2)},${r.totalPaid.toFixed(2)},${r.pendingBalance.toFixed(2)},${r.settlementRate}%`
    ),
  ];
  return lines.join("\n");
}
