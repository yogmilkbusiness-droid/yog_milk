import { SupabaseClient } from "@supabase/supabase-js";
import {
  OperationsAnalyticsSummary,
  StatusDistributionItem,
  TimeTrendPoint,
  TopProductAnalytics,
  TopRetailerAnalytics,
} from "@/lib/contracts/analytics";
import { csvEscapeCell } from "@/lib/utils/export";

function getIstRangeStart(
  range: OperationsAnalyticsSummary["dateRange"]
): string | null {
  if (range === "ALL_TIME") return null;
  const now = new Date();
  const istMs = now.getTime() + 5.5 * 60 * 60 * 1000;
  const ist = new Date(istMs);
  if (range === "TODAY") {
    ist.setUTCHours(0, 0, 0, 0);
  } else if (range === "LAST_7_DAYS") {
    ist.setUTCDate(ist.getUTCDate() - 6);
    ist.setUTCHours(0, 0, 0, 0);
  } else if (range === "CURRENT_MONTH") {
    ist.setUTCDate(1);
    ist.setUTCHours(0, 0, 0, 0);
  }
  return new Date(ist.getTime() - 5.5 * 60 * 60 * 1000).toISOString();
}

export function generateOperationsCsv(
  summary: OperationsAnalyticsSummary
): string {
  const lines: string[] = [
    [
      "YOG MILK Non-GST Operations Report",
      summary.dateRange,
      new Date().toISOString(),
    ]
      .map(csvEscapeCell)
      .join(","),
    "",
    ["Metric", "Value"].map(csvEscapeCell).join(","),
    ["Total Orders", summary.totalOrderVolume].map(csvEscapeCell).join(","),
    [
      "Total Order Value (INR)",
      summary.totalOrderValue.toFixed(2),
    ]
      .map(csvEscapeCell)
      .join(","),
    [
      "Payments Collected (INR)",
      summary.totalPaymentsCollected.toFixed(2),
    ]
      .map(csvEscapeCell)
      .join(","),
    [
      "Online / Razorpay Collected (INR)",
      summary.upiPaymentsTotal.toFixed(2),
    ]
      .map(csvEscapeCell)
      .join(","),
    [
      "COD / Manual Collected (INR)",
      summary.codPaymentsTotal.toFixed(2),
    ]
      .map(csvEscapeCell)
      .join(","),
    [
      "Pending Balance (INR)",
      summary.totalPendingBalance.toFixed(2),
    ]
      .map(csvEscapeCell)
      .join(","),
    [
      "Delivery Completion Rate (%)",
      summary.deliveryCompletionRate,
    ]
      .map(csvEscapeCell)
      .join(","),
    "",
    ["Period", "Orders", "Order Value (INR)", "Collected (INR)", "Pending (INR)"]
      .map(csvEscapeCell)
      .join(","),
    ...summary.dailyTrends.map((t) =>
      [
        t.label,
        t.orderCount,
        t.orderValue.toFixed(2),
        t.paymentsCollected.toFixed(2),
        t.pendingAmount.toFixed(2),
      ]
        .map(csvEscapeCell)
        .join(",")
    ),
  ];
  return lines.join("\n");
}

export class SupabaseReportsRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  async getOperationsAnalytics(
    dateRange: OperationsAnalyticsSummary["dateRange"]
  ): Promise<OperationsAnalyticsSummary> {
    const fromIso = getIstRangeStart(dateRange);
    const istStartDay = fromIso
      ? new Date(new Date(fromIso).getTime() + 5.5 * 60 * 60 * 1000)
          .toISOString()
          .slice(0, 10)
      : null;

    let ordersReq = this.supabase
      .from("orders")
      .select(
        "id, retailer_id, order_status, payment_status, payment_method, total_payable, amount_paid, placed_at, order_items(product_id, product_name_snapshot, pack_size_snapshot, quantity, line_total)"
      )
      .order("placed_at", { ascending: false })
      .limit(1000);

    if (fromIso) ordersReq = ordersReq.gte("placed_at", fromIso);

    let dailyViewReq = this.supabase
      .from("v_daily_revenue_summary")
      .select("order_day, order_count, gross_billed, collected_revenue, pending_cod")
      .order("order_day", { ascending: true })
      .limit(60);

    if (istStartDay) {
      dailyViewReq = dailyViewReq.gte("order_day", istStartDay);
    }

    const [
      ordersRes,
      dailyViewRes,
      topProdRes,
      retailer360Res,
      retailersRes,
      productsRes,
      bizInfoRes,
    ] = await Promise.all([
      ordersReq,
      dailyViewReq,
      this.supabase
        .from("v_top_products_summary")
        .select(
          "product_id, product_name, pack_size, total_units_sold, total_revenue"
        )
        .order("total_revenue", { ascending: false })
        .limit(10),
      this.supabase
        .from("v_retailer_360_summary")
        .select(
          "retailer_id, business_name, total_orders_count, total_billed_value, total_payments_received, outstanding_balance"
        )
        .order("total_billed_value", { ascending: false })
        .limit(15),
      this.supabase
        .from("retailers")
        .select(
          "id, business_name, owner_name, area, has_pending_payment_block, approval_status"
        )
        .limit(500),
      this.supabase
        .from("products")
        .select("id, stock_in_crates, is_available, is_active, categories(name_en)")
        .limit(500),
      this.supabase.rpc("get_public_business_info").maybeSingle(),
    ]);

    if (ordersRes.error) throw new Error(ordersRes.error.message);
    if (dailyViewRes.error) throw new Error(dailyViewRes.error.message);
    if (topProdRes.error) throw new Error(topProdRes.error.message);
    if (retailer360Res.error) throw new Error(retailer360Res.error.message);
    if (retailersRes.error) throw new Error(retailersRes.error.message);
    if (productsRes.error) throw new Error(productsRes.error.message);

    const orders = (ordersRes.data ?? []) as Array<{
      id: string;
      retailer_id: string;
      order_status: string;
      payment_status: string;
      payment_method: string;
      total_payable: number | string;
      amount_paid: number | string;
      placed_at: string;
      order_items?: Array<{
        product_id: string;
        product_name_snapshot: string;
        pack_size_snapshot: string;
        quantity: number;
        line_total: number | string;
      }>;
    }>;

    const nonCancelled = orders.filter((o) => o.order_status !== "CANCELLED");
    let totalOrderValue = 0;
    let totalPaymentsCollected = 0;
    let upiPaymentsTotal = 0;
    let codPaymentsTotal = 0;
    let totalPendingBalance = 0;

    for (const o of nonCancelled) {
      const total = Number(o.total_payable ?? 0);
      const paid = Number(o.amount_paid ?? 0);
      totalOrderValue += total;
      totalPaymentsCollected += paid;
      if (o.payment_method !== "COD") upiPaymentsTotal += paid;
      else codPaymentsTotal += paid;
      if (o.payment_status !== "PAID") {
        totalPendingBalance += Math.max(0, total - paid);
      }
    }

    const deliveredCount = nonCancelled.filter(
      (o) => o.order_status === "DELIVERED"
    ).length;
    const failedCount = orders.filter(
      (o) => o.order_status === "DELIVERY_FAILED"
    ).length;

    const statusCounts: Record<string, number> = {};
    for (const o of orders) {
      statusCounts[o.order_status] = (statusCounts[o.order_status] ?? 0) + 1;
    }

    const totalForPct = Math.max(1, orders.length);
    const statusDistribution: StatusDistributionItem[] = [
      {
        status: "DELIVERED",
        label: "Delivered",
        count: statusCounts.DELIVERED ?? 0,
        percentage: Math.round(((statusCounts.DELIVERED ?? 0) / totalForPct) * 100),
        color: "#059669",
      },
      {
        status: "OUT_FOR_DELIVERY",
        label: "Out for Delivery",
        count: statusCounts.OUT_FOR_DELIVERY ?? 0,
        percentage: Math.round(
          ((statusCounts.OUT_FOR_DELIVERY ?? 0) / totalForPct) * 100
        ),
        color: "#fc8127",
      },
      {
        status: "PROCESSING",
        label: "Processing & Ready",
        count:
          (statusCounts.CONFIRMED ?? 0) +
          (statusCounts.PROCESSING ?? 0) +
          (statusCounts.READY_FOR_DELIVERY ?? 0),
        percentage: Math.round(
          (((statusCounts.CONFIRMED ?? 0) +
            (statusCounts.PROCESSING ?? 0) +
            (statusCounts.READY_FOR_DELIVERY ?? 0)) /
            totalForPct) *
            100
        ),
        color: "#051256",
      },
      {
        status: "PLACED",
        label: "Placed",
        count: statusCounts.PLACED ?? 0,
        percentage: Math.round(((statusCounts.PLACED ?? 0) / totalForPct) * 100),
        color: "#d97706",
      },
      {
        status: "CANCELLED",
        label: "Cancelled",
        count: statusCounts.CANCELLED ?? 0,
        percentage: Math.round(((statusCounts.CANCELLED ?? 0) / totalForPct) * 100),
        color: "#e11d48",
      },
    ];

    const dailyTrends: TimeTrendPoint[] = (dailyViewRes.data ?? []).map((d) => {
      const r = d as Record<string, unknown>;
      const day = String(r.order_day);
      return {
        period: day,
        label: new Date(day).toLocaleDateString("en-IN", {
          day: "2-digit",
          month: "short",
        }),
        orderCount: Number(r.order_count ?? 0),
        orderValue: Number(r.gross_billed ?? 0),
        paymentsCollected: Number(r.collected_revenue ?? 0),
        pendingAmount: Number(r.pending_cod ?? 0),
      };
    });

    const monthlyMap = new Map<string, TimeTrendPoint>();
    for (const pt of dailyTrends) {
      const monthKey = pt.period.slice(0, 7);
      const existing = monthlyMap.get(monthKey) ?? {
        period: monthKey,
        label: new Date(`${monthKey}-01`).toLocaleDateString("en-IN", {
          month: "short",
          year: "numeric",
        }),
        orderCount: 0,
        orderValue: 0,
        paymentsCollected: 0,
        pendingAmount: 0,
      };
      existing.orderCount += pt.orderCount;
      existing.orderValue += pt.orderValue;
      existing.paymentsCollected += pt.paymentsCollected;
      existing.pendingAmount += pt.pendingAmount;
      monthlyMap.set(monthKey, existing);
    }

    const productMeta = new Map<
      string,
      { category: string; stockStatus: string }
    >();
    for (const p of productsRes.data ?? []) {
      const row = p as {
        id: string;
        stock_in_crates: number;
        is_available: boolean;
        is_active: boolean;
        categories?: { name_en?: string } | Array<{ name_en?: string }> | null;
      };
      const cat = Array.isArray(row.categories)
        ? row.categories[0]
        : row.categories;
      const stockStatus = !row.is_active
        ? "INACTIVE"
        : !row.is_available
          ? "UNAVAILABLE"
          : row.stock_in_crates > 0
            ? `${row.stock_in_crates} Crates`
            : "ACTIVE";
      productMeta.set(String(row.id), {
        category: cat?.name_en?.trim() || "Uncategorized",
        stockStatus,
      });
    }

    const retailerMeta = new Map<
      string,
      { businessName: string; ownerName: string; area: string; hasBlock: boolean }
    >();
    let blockedRetailersCount = 0;
    for (const r of retailersRes.data ?? []) {
      const row = r as Record<string, unknown>;
      const hasBlock = Boolean(row.has_pending_payment_block);
      if (hasBlock || row.approval_status === "BLOCKED") {
        blockedRetailersCount += 1;
      }
      retailerMeta.set(String(row.id), {
        businessName: String(row.business_name ?? "Retailer"),
        ownerName: String(row.owner_name ?? ""),
        area: String(row.area ?? ""),
        hasBlock,
      });
    }

    let topProducts: TopProductAnalytics[];
    let topRetailers: TopRetailerAnalytics[];

    if (fromIso) {
      const prodAgg = new Map<string, TopProductAnalytics>();
      const retAgg = new Map<string, TopRetailerAnalytics>();

      for (const o of nonCancelled) {
        const billed = Number(o.total_payable ?? 0);
        const paid = Number(o.amount_paid ?? 0);
        const due =
          o.payment_status !== "PAID" ? Math.max(0, billed - paid) : 0;
        const rMeta = retailerMeta.get(String(o.retailer_id));
        const existingRet = retAgg.get(String(o.retailer_id)) ?? {
          retailerId: String(o.retailer_id),
          shopName: rMeta?.businessName ?? "Retailer",
          ownerName: rMeta?.ownerName ?? "",
          area: rMeta?.area ?? "",
          orderCount: 0,
          totalBilledValue: 0,
          totalPaid: 0,
          pendingBalance: 0,
          settlementRate: 100,
        };
        existingRet.orderCount += 1;
        existingRet.totalBilledValue += billed;
        existingRet.totalPaid += paid;
        existingRet.pendingBalance += due;
        existingRet.settlementRate =
          existingRet.totalBilledValue > 0
            ? Math.round(
                (existingRet.totalPaid / existingRet.totalBilledValue) * 100
              )
            : 100;
        retAgg.set(String(o.retailer_id), existingRet);

        for (const it of o.order_items ?? []) {
          const pMeta = productMeta.get(String(it.product_id));
          const existingProd = prodAgg.get(String(it.product_id)) ?? {
            productId: String(it.product_id),
            productName: String(it.product_name_snapshot ?? "Product"),
            category: pMeta?.category ?? "Uncategorized",
            packSize: String(it.pack_size_snapshot ?? ""),
            unitsSold: 0,
            totalRevenue: 0,
            stockStatus: pMeta?.stockStatus ?? "ACTIVE",
          };
          existingProd.unitsSold += Number(it.quantity ?? 0);
          existingProd.totalRevenue += Number(it.line_total ?? 0);
          prodAgg.set(String(it.product_id), existingProd);
        }
      }

      topProducts = Array.from(prodAgg.values())
        .sort((a, b) => b.totalRevenue - a.totalRevenue)
        .slice(0, 10);
      topRetailers = Array.from(retAgg.values())
        .sort((a, b) => b.totalBilledValue - a.totalBilledValue)
        .slice(0, 15);
    } else {
      topProducts = (topProdRes.data ?? []).map((p) => {
        const r = p as Record<string, unknown>;
        const pMeta = productMeta.get(String(r.product_id));
        return {
          productId: String(r.product_id),
          productName: String(r.product_name ?? "Product"),
          category: pMeta?.category ?? "Uncategorized",
          packSize: String(r.pack_size ?? ""),
          unitsSold: Number(r.total_units_sold ?? 0),
          totalRevenue: Number(r.total_revenue ?? 0),
          stockStatus: pMeta?.stockStatus ?? "ACTIVE",
        };
      });

      topRetailers = (retailer360Res.data ?? []).map((r) => {
        const row = r as Record<string, unknown>;
        const billed = Number(row.total_billed_value ?? 0);
        const paid = Number(row.total_payments_received ?? 0);
        const meta = retailerMeta.get(String(row.retailer_id));
        return {
          retailerId: String(row.retailer_id),
          shopName: String(row.business_name ?? "Retailer"),
          ownerName: meta?.ownerName ?? "",
          area: meta?.area ?? "",
          orderCount: Number(row.total_orders_count ?? 0),
          totalBilledValue: billed,
          totalPaid: paid,
          pendingBalance: Number(row.outstanding_balance ?? 0),
          settlementRate: billed > 0 ? Math.round((paid / billed) * 100) : 100,
        };
      });
    }

    const biz = (bizInfoRes.data ?? {}) as {
      firm_name?: string;
      fssai_license_number?: string;
    };
    const rawFssai = (biz.fssai_license_number ?? "").trim();
    const cleanedFssai =
      rawFssai && rawFssai.toUpperCase() !== "PENDING_CONFIGURATION"
        ? rawFssai
        : undefined;

    return {
      dateRange,
      firmName: biz.firm_name?.trim() || "YOG MILK",
      fssaiNumber: cleanedFssai,
      totalOrderVolume: nonCancelled.length,
      totalOrderValue,
      totalPaymentsCollected,
      upiPaymentsTotal,
      codPaymentsTotal,
      totalPendingBalance,
      blockedRetailersCount,
      deliveryCompletionRate:
        nonCancelled.length > 0
          ? Math.round((deliveredCount / nonCancelled.length) * 100)
          : 0,
      onTimeDawnDispatches: deliveredCount,
      failedDispatches: failedCount,
      statusDistribution,
      dailyTrends,
      weeklyTrends: dailyTrends.slice(-7),
      monthlyTrends: Array.from(monthlyMap.values()),
      topProducts,
      topRetailers,
    };
  }
}
