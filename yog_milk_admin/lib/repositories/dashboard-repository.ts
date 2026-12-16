import { SupabaseClient } from "@supabase/supabase-js";
import { Order } from "@/lib/contracts/order";

export type DashboardDateRange =
  | "TODAY"
  | "YESTERDAY"
  | "LAST_7_DAYS"
  | "ALL_ORDERS";

export interface LiveDashboardMetrics {
  hubName: string;
  ordersInRange: number;
  ordersDeltaLabel: string;
  awaitingActionCount: number;
  processingCount: number;
  deliveriesDueCount: number;
  deliveriesDueAreas: number;
  deliveredCount: number;
  cancelledCount: number;
  activeRetailersCount: number;
  suspendedRetailersCount: number;
  totalOrderValue: number;
  avgBasketValue: number;
  paymentsCollected: number;
  paymentsCollectedPercent: number;
  onlineCollected: number;
  codCollected: number;
  pendingPayments: number;
  codPendingOrdersCount: number;
  onlineVerifyingOrdersCount: number;
}

export interface LiveHourlyIntakePoint {
  time: string;
  dawnDispatch: number;
  afternoonIntake: number;
  highlight?: string;
}

export interface LiveStatusSegment {
  name: string;
  count: number;
  percentage: number;
  color: string;
  badgeVariant: string;
}

export interface LiveAdminActivity {
  id: string;
  title: string;
  description: string;
  timestamp: string;
  adminName: string;
  adminRole: string;
  category: "PAYMENT" | "LOGISTICS" | "ORDER" | "RETAILER" | "SYSTEM";
}

export interface LiveSearchHit {
  type: "Order" | "Shop" | "Product" | "Bill";
  id: string;
  title: string;
  subtitle: string;
  href: string;
}

function getIstDayStartUtc(offsetDays = 0): Date {
  const now = new Date();
  const istMs = now.getTime() + 5.5 * 60 * 60 * 1000;
  const istDate = new Date(istMs);
  istDate.setUTCDate(istDate.getUTCDate() + offsetDays);
  istDate.setUTCHours(0, 0, 0, 0);
  return new Date(istDate.getTime() - 5.5 * 60 * 60 * 1000);
}

function getRangeBounds(range: DashboardDateRange): {
  fromIso: string | null;
  toIso: string | null;
} {
  if (range === "TODAY") {
    return {
      fromIso: getIstDayStartUtc(0).toISOString(),
      toIso: null,
    };
  }
  if (range === "YESTERDAY") {
    return {
      fromIso: getIstDayStartUtc(-1).toISOString(),
      toIso: getIstDayStartUtc(0).toISOString(),
    };
  }
  if (range === "LAST_7_DAYS") {
    return {
      fromIso: getIstDayStartUtc(-6).toISOString(),
      toIso: null,
    };
  }
  return { fromIso: null, toIso: null };
}

let dashboardRealtimeChannelSeq = 0;

export class SupabaseDashboardRepository {
  constructor(private readonly supabase: SupabaseClient) { }

  async getOverview(range: DashboardDateRange): Promise<{
    metrics: LiveDashboardMetrics;
    exportRows: (string | number | null)[][];
  }> {
    const { fromIso, toIso } = getRangeBounds(range);

    let ordersReq = this.supabase
      .from("orders")
      .select(
        "id, order_code, order_status, payment_status, payment_method, total_payable, amount_paid, placed_at, scheduled_slot, retailers(area, business_name)"
      )
      .order("placed_at", { ascending: false })
      .limit(500);

    if (fromIso) ordersReq = ordersReq.gte("placed_at", fromIso);
    if (toIso) ordersReq = ordersReq.lt("placed_at", toIso);

    const [ordersRes, retailersRes, deliveriesRes, settingsRes] =
      await Promise.all([
        ordersReq,
        this.supabase
          .from("retailers")
          .select("id, approval_status")
          .limit(1000),
        this.supabase
          .from("deliveries")
          .select("id, delivery_status, order_id")
          .not("delivery_status", "in", "(DELIVERED,RETURNED)")
          .limit(500),
        this.supabase
          .from("business_settings")
          .select("firm_name, central_hub_address")
          .eq("id", 1)
          .maybeSingle(),
      ]);

    if (ordersRes.error) throw new Error(ordersRes.error.message);
    if (retailersRes.error) throw new Error(retailersRes.error.message);
    if (deliveriesRes.error) throw new Error(deliveriesRes.error.message);

    const orders = (ordersRes.data ?? []) as Array<{
      id: string;
      order_code: string;
      order_status: string;
      payment_status: string;
      payment_method: string;
      total_payable: number | string;
      amount_paid: number | string;
      placed_at: string;
      scheduled_slot: string;
      retailers:
      | { area: string; business_name: string }
      | Array<{ area: string; business_name: string }>
      | null;
    }>;

    const nonCancelled = orders.filter((o) => o.order_status !== "CANCELLED");
    const cancelledCount = orders.filter(
      (o) => o.order_status === "CANCELLED"
    ).length;

    let totalOrderValue = 0;
    let paymentsCollected = 0;
    let onlineCollected = 0;
    let codCollected = 0;
    let pendingPayments = 0;
    let codPendingOrdersCount = 0;
    let onlineVerifyingOrdersCount = 0;

    const areaSet = new Set<string>();

    for (const o of nonCancelled) {
      const total = Number(o.total_payable ?? 0);
      const paid = Number(o.amount_paid ?? 0);
      totalOrderValue += total;
      paymentsCollected += paid;

      if (paid > 0) {
        if (o.payment_method !== "COD") onlineCollected += paid;
        else codCollected += paid;
      }

      const due = Math.max(0, total - paid);
      if (due > 0 && o.payment_status !== "PAID") {
        pendingPayments += due;
        if (o.payment_method !== "COD") onlineVerifyingOrdersCount += 1;
        else codPendingOrdersCount += 1;
      }

      const ret = Array.isArray(o.retailers) ? o.retailers[0] : o.retailers;
      if (ret?.area) areaSet.add(ret.area);
    }

    const retailers = (retailersRes.data ?? []) as Array<{
      id: string;
      approval_status: string;
    }>;

    const activeRetailersCount = retailers.filter(
      (r) => r.approval_status === "APPROVED"
    ).length;
    const suspendedRetailersCount = retailers.filter(
      (r) =>
        r.approval_status === "SUSPENDED" ||
        r.approval_status === "BLOCKED" ||
        r.approval_status === "DEACTIVATED"
    ).length;

    const bizSettings = settingsRes.data as {
      firm_name?: string;
      central_hub_address?: string;
    } | null;
    const hubRaw = (bizSettings?.central_hub_address ?? "").trim();
    const isHubConfigured =
      hubRaw.length > 0 && hubRaw.toUpperCase() !== "PENDING_CONFIGURATION";
    const hubName = isHubConfigured
      ? hubRaw.split(",")[0].trim()
      : (bizSettings?.firm_name?.trim() || "Hub Configuration Pending");

    const exportRows = orders.map((o) => {
      const ret = Array.isArray(o.retailers) ? o.retailers[0] : o.retailers;
      return [
        o.order_code,
        ret?.business_name ?? "Retailer",
        ret?.area ?? "",
        o.order_status,
        o.payment_method,
        o.payment_status,
        Number(o.total_payable ?? 0).toFixed(2),
        Number(o.amount_paid ?? 0).toFixed(2),
        o.placed_at,
      ];
    });

    return {
      metrics: {
        hubName,
        ordersInRange: nonCancelled.length,
        ordersDeltaLabel:
          range === "TODAY"
            ? "Today (IST)"
            : range === "YESTERDAY"
              ? "Yesterday (IST)"
              : range === "LAST_7_DAYS"
                ? "Last 7 Days"
                : "All Recorded",
        awaitingActionCount: nonCancelled.filter(
          (o) => o.order_status === "PLACED"
        ).length,
        processingCount: nonCancelled.filter(
          (o) =>
            o.order_status === "CONFIRMED" ||
            o.order_status === "PROCESSING" ||
            o.order_status === "READY_FOR_DELIVERY"
        ).length,
        deliveriesDueCount: (deliveriesRes.data ?? []).length,
        deliveriesDueAreas: areaSet.size,
        deliveredCount: nonCancelled.filter(
          (o) => o.order_status === "DELIVERED"
        ).length,
        cancelledCount,
        activeRetailersCount,
        suspendedRetailersCount,
        totalOrderValue,
        avgBasketValue:
          nonCancelled.length > 0 ? totalOrderValue / nonCancelled.length : 0,
        paymentsCollected,
        paymentsCollectedPercent:
          totalOrderValue > 0
            ? Math.round((paymentsCollected / totalOrderValue) * 100)
            : 0,
        onlineCollected,
        codCollected,
        pendingPayments,
        codPendingOrdersCount,
        onlineVerifyingOrdersCount,
      },
      exportRows,
    };
  }

  async getChartsData(range: DashboardDateRange = "ALL_ORDERS"): Promise<{
    hourlyCurve: LiveHourlyIntakePoint[];
    statusDist: LiveStatusSegment[];
  }> {
    const { fromIso, toIso } = getRangeBounds(range);
    let chartReq = this.supabase
      .from("orders")
      .select("id, order_status, placed_at")
      .order("placed_at", { ascending: false })
      .limit(500);

    if (fromIso) chartReq = chartReq.gte("placed_at", fromIso);
    if (toIso) chartReq = chartReq.lt("placed_at", toIso);

    const { data, error } = await chartReq;

    if (error) throw new Error(error.message);
    const rows = (data ?? []) as Array<{
      id: string;
      order_status: string;
      placed_at: string;
    }>;

    const hourBuckets: Array<{ label: string; start: number; end: number }> = [
      { label: "4-6 AM", start: 4, end: 6 },
      { label: "6-8 AM", start: 6, end: 8 },
      { label: "8-11 AM", start: 8, end: 11 },
      { label: "11-2 PM", start: 11, end: 14 },
      { label: "2-5 PM", start: 14, end: 17 },
      { label: "5-9 PM", start: 17, end: 21 },
    ];

    const hourlyCurve: LiveHourlyIntakePoint[] = hourBuckets.map((b, i) => ({
      time: b.label,
      dawnDispatch: 0,
      afternoonIntake: 0,
      highlight: i < 2 ? "Dawn Dispatch" : undefined,
    }));

    const statusCounts: Record<string, number> = {
      PLACED: 0,
      CONFIRMED: 0,
      PROCESSING: 0,
      READY_FOR_DELIVERY: 0,
      OUT_FOR_DELIVERY: 0,
      DELIVERED: 0,
      CANCELLED: 0,
    };

    for (const row of rows) {
      const istMs = new Date(row.placed_at).getTime() + 5.5 * 60 * 60 * 1000;
      const hr = new Date(istMs).getUTCHours();
      const idx = hourBuckets.findIndex((b) => hr >= b.start && hr < b.end);
      if (idx >= 0) {
        if (hr < 8) hourlyCurve[idx].dawnDispatch += 1;
        else hourlyCurve[idx].afternoonIntake += 1;
      }
      if (row.order_status in statusCounts) {
        statusCounts[row.order_status] += 1;
      }
    }

    const total = Math.max(1, rows.length);
    const defs: Array<{
      key: string;
      label: string;
      colorClass: string;
      badgeVariant: string;
    }> = [
        {
          key: "DELIVERED",
          label: "Delivered",
          colorClass: "#059669",
          badgeVariant: "delivered",
        },
        {
          key: "OUT_FOR_DELIVERY",
          label: "On the Way",
          colorClass: "#fc8127",
          badgeVariant: "outForDelivery",
        },
        {
          key: "PROCESSING",
          label: "Packing",
          colorClass: "#051256",
          badgeVariant: "processing",
        },
        {
          key: "PLACED",
          label: "Needs Action",
          colorClass: "#d97706",
          badgeVariant: "placed",
        },
        {
          key: "CANCELLED",
          label: "Cancelled",
          colorClass: "#e11d48",
          badgeVariant: "cancelled",
        },
      ];

    const statusDist: LiveStatusSegment[] = defs.map((d) => {
      const count =
        d.key === "PROCESSING"
          ? statusCounts.CONFIRMED +
          statusCounts.PROCESSING +
          statusCounts.READY_FOR_DELIVERY
          : statusCounts[d.key] ?? 0;
      return {
        name: d.label,
        count,
        percentage: Math.round((count / total) * 100),
        color: d.colorClass,
        badgeVariant: d.badgeVariant,
      };
    });

    return { hourlyCurve, statusDist };
  }

  async getRecentOrders(): Promise<Order[]> {
    const { data, error } = await this.supabase
      .from("orders")
      .select(
        "id, order_code, retailer_id, placed_at, order_status, payment_status, payment_method, subtotal, delivery_charge, total_payable, amount_paid, scheduled_slot, delivery_address, special_instructions, retailers(business_name, owner_name, phone, area), deliveries(delivery_status, driver_name, driver_phone, common_van_info)"
      )
      .order("placed_at", { ascending: false })
      .limit(20);

    if (error) throw new Error(error.message);

    return (data ?? []).map((row) => {
      const r = row as Record<string, unknown>;
      const retRaw = Array.isArray(r.retailers) ? r.retailers[0] : r.retailers;
      const ret = (retRaw ?? {}) as Record<string, unknown>;
      const delRaw = Array.isArray(r.deliveries)
        ? r.deliveries[0]
        : r.deliveries;
      const del = (delRaw ?? {}) as Record<string, unknown>;
      return {
        id: String(r.id),
        orderCode: String(r.order_code),
        retailerId: String(r.retailer_id),
        retailerName: String(ret.owner_name ?? ret.business_name ?? "Retailer"),
        retailerBusinessName: String(ret.business_name ?? "Retailer"),
        retailerPhone: String(ret.phone ?? ""),
        retailerArea: String(ret.area ?? ""),
        orderDate: new Date(String(r.placed_at)).toLocaleString("en-IN", {
          day: "2-digit",
          month: "short",
          hour: "2-digit",
          minute: "2-digit",
        }),
        deliverySlot: String(r.scheduled_slot ?? ""),
        scheduledSlot: String(r.scheduled_slot ?? ""),
        deliveryAddress: String(r.delivery_address ?? ""),
        orderStatus: String(r.order_status) as Order["orderStatus"],
        paymentStatus: String(r.payment_status) as Order["paymentStatus"],
        paymentMethod: String(r.payment_method) as Order["paymentMethod"],
        deliveryStatus: String(
          del.delivery_status ?? "NOT_ASSIGNED"
        ) as Order["deliveryStatus"],
        deliveryDriverName: del.driver_name ? String(del.driver_name) : undefined,
        deliveryDriverPhone: del.driver_phone ? String(del.driver_phone) : undefined,
        deliveryVehicleNumber: del.common_van_info ? String(del.common_van_info) : undefined,
        items: [],
        subtotal: Number(r.subtotal ?? 0),
        deliveryCharge: Number(r.delivery_charge ?? 0),
        totalPayable: Number(r.total_payable ?? 0),
        specialInstructions: (r.special_instructions as string | null) ?? undefined,
      };
    });
  }

  async getRecentActivities(): Promise<LiveAdminActivity[]> {
    const { data, error } = await this.supabase
      .from("audit_logs")
      .select(
        "id, action_label, target_entity_type, target_entity_id, actor_name, actor_role, created_at"
      )
      .order("created_at", { ascending: false })
      .limit(6);

    if (error) throw new Error(error.message);

    return (data ?? []).map((row) => {
      const r = row as Record<string, unknown>;
      const ent = String(r.target_entity_type ?? "SYSTEM").toUpperCase();
      let category: LiveAdminActivity["category"] = "SYSTEM";
      if (ent.includes("PAYMENT")) category = "PAYMENT";
      else if (ent.includes("DELIVERY")) category = "LOGISTICS";
      else if (ent.includes("ORDER")) category = "ORDER";
      else if (ent.includes("RETAILER")) category = "RETAILER";

      const actorName = String(r.actor_name ?? "Admin");
      const actorRole = String(r.actor_role ?? "ADMIN");
      return {
        id: String(r.id),
        title: String(r.action_label ?? "Activity"),
        description: `${actorName} • ${String(r.target_entity_id ?? "")}`,
        timestamp: new Date(String(r.created_at)).toLocaleTimeString("en-IN", {
          hour: "2-digit",
          minute: "2-digit",
        }),
        adminName: actorName,
        adminRole: actorRole,
        category,
      };
    });
  }

  async getSidebarCounts(): Promise<{
    orders: number;
    payments: number;
    deliveries: number;
  }> {
    const [ordersRes, paymentsRes, deliveriesRes] = await Promise.all([
      this.supabase
        .from("orders")
        .select("id", { count: "exact", head: true })
        .in("order_status", ["PLACED", "CONFIRMED"]),
      this.supabase
        .from("payments")
        .select("id", { count: "exact", head: true })
        .in("payment_status", ["PENDING", "PARTIALLY_PAID"]),
      this.supabase
        .from("deliveries")
        .select("id", { count: "exact", head: true })
        .not("delivery_status", "in", "(DELIVERED,RETURNED)"),
    ]);

    return {
      orders: ordersRes.count ?? 0,
      payments: paymentsRes.count ?? 0,
      deliveries: deliveriesRes.count ?? 0,
    };
  }

  async searchEntities(query: string): Promise<LiveSearchHit[]> {
    const clean = query.trim().replace(/[%_,]/g, "");
    if (!clean) return [];

    const [ordersRes, retailersRes, productsRes, invoicesRes] =
      await Promise.all([
        this.supabase
          .from("orders")
          .select("id, order_code, order_status, total_payable, retailers(business_name)")
          .ilike("order_code", `%${clean}%`)
          .limit(3),
        this.supabase
          .from("retailers")
          .select("id, business_name, owner_name, area, city, approval_status")
          .or(
            `business_name.ilike.%${clean}%,owner_name.ilike.%${clean}%,phone.ilike.%${clean}%,area.ilike.%${clean}%`
          )
          .limit(3),
        this.supabase
          .from("products")
          .select("id, name, sku, pack_size, price")
          .or(`name.ilike.%${clean}%,sku.ilike.%${clean}%`)
          .limit(3),
        this.supabase
          .from("invoices")
          .select("id, invoice_number, order_code, total_payable")
          .or(`invoice_number.ilike.%${clean}%,order_code.ilike.%${clean}%`)
          .limit(3),
      ]);

    const hits: LiveSearchHit[] = [];

    for (const row of ordersRes.data ?? []) {
      const r = row as Record<string, unknown>;
      const ret = Array.isArray(r.retailers) ? r.retailers[0] : r.retailers;
      hits.push({
        type: "Order",
        id: String(r.id),
        title: `${r.order_code} · ${(ret as { business_name?: string } | null)?.business_name ?? "Retailer"
          }`,
        subtitle: `${String(r.order_status).replace(/_/g, " ")} · ₹${Number(
          r.total_payable ?? 0
        ).toFixed(2)}`,
        href: `/orders?id=${r.id}`,
      });
    }

    for (const row of retailersRes.data ?? []) {
      const r = row as Record<string, unknown>;
      hits.push({
        type: "Shop",
        id: String(r.id),
        title: `${r.business_name} (${r.owner_name})`,
        subtitle: `${r.area}, ${r.city} · ${r.approval_status}`,
        href: `/retailers/${r.id}`,
      });
    }

    for (const row of productsRes.data ?? []) {
      const r = row as Record<string, unknown>;
      hits.push({
        type: "Product",
        id: String(r.id),
        title: `${r.name} (${r.pack_size})`,
        subtitle: `${r.sku} · ₹${Number(r.price ?? 0).toFixed(2)}`,
        href: "/catalog",
      });
    }

    for (const row of invoicesRes.data ?? []) {
      const r = row as Record<string, unknown>;
      hits.push({
        type: "Bill",
        id: String(r.id),
        title: String(r.invoice_number),
        subtitle: `Order ${r.order_code} · ₹${Number(r.total_payable ?? 0).toFixed(2)}`,
        href: "/invoices",
      });
    }

    return hits.slice(0, 8);
  }

  subscribeRealtime(onChange: () => void): () => void {
    dashboardRealtimeChannelSeq += 1;
    const channel = this.supabase
      .channel(`admin-dashboard-live-${dashboardRealtimeChannelSeq}-${Date.now()}`)
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "orders" },
        onChange
      )
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "deliveries" },
        onChange
      )
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "notifications" },
        onChange
      )
      .subscribe();

    return () => {
      void this.supabase.removeChannel(channel);
    };
  }
}
