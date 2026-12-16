import { SupabaseClient } from "@supabase/supabase-js";
import { nextRealtimeChannelName } from "@/lib/supabase/realtime";
import { DeliveryConsignment } from "@/lib/contracts/delivery";
import { DeliveryStatus, OrderStatus } from "@/lib/contracts/order";

export interface DeliveryListQuery {
  page: number;
  pageSize: number;
  search?: string;
  status?: DeliveryStatus | "all";
  dateFilter?: "all" | "today" | "yesterday";
  sortOrder?: "newest" | "oldest";
}

export interface DeliveryDashboardStats {
  total: number;
  notAssigned: number;
  assigned: number;
  pickedUp: number;
  outForDelivery: number;
  delivered: number;
  failed: number;
}

export interface DeliveryHistoryItem {
  id: string;
  fromStatus?: DeliveryStatus;
  toStatus: DeliveryStatus;
  title: string;
  description: string;
  note?: string;
  actorName: string;
  timestamp: string;
}

export interface LiveDeliveryConsignment extends DeliveryConsignment {
  deliveryId: string;
  orderStatus: OrderStatus;
  createdAtFormatted: string;
  updatedAtFormatted: string;
}

export interface DeliveryListResult {
  deliveries: LiveDeliveryConsignment[];
  totalCount: number;
  stats: DeliveryDashboardStats;
}

interface DeliveryRow {
  id: string;
  delivery_code: string;
  order_id: string;
  retailer_id: string;
  driver_name: string | null;
  driver_phone: string | null;
  common_van_info: string;
  delivery_status: DeliveryStatus;
  scheduled_slot: string;
  dispatched_at: string | null;
  delivered_at: string | null;
  failure_reason: string | null;
  follow_up_action: string | null;
  dispatch_notes: string | null;
  created_at: string;
  updated_at: string;
  orders?:
    | {
        id: string;
        order_code: string;
        order_status: OrderStatus;
        payment_method: "COD" | "ONLINE";
        total_payable: string | number;
        delivery_address: string;
        order_items?: Array<{
          product_name_snapshot: string;
          quantity: number;
          crate_count: number;
        }>;
      }
    | Array<{
        id: string;
        order_code: string;
        order_status: OrderStatus;
        payment_method: "COD" | "ONLINE";
        total_payable: string | number;
        delivery_address: string;
        order_items?: Array<{
          product_name_snapshot: string;
          quantity: number;
          crate_count: number;
        }>;
      }>
    | null;
  retailers?:
    | {
        id: string;
        business_name: string;
        phone: string;
        area: string;
      }
    | Array<{
        id: string;
        business_name: string;
        phone: string;
        area: string;
      }>
    | null;
}

function firstOrSingle<T>(val: T | T[] | null | undefined): T | undefined {
  if (!val) return undefined;
  return Array.isArray(val) ? val[0] : val;
}

function getIstDayBoundsUtc(dayOffset: 0 | -1): { startIso: string; endIso: string } {
  const istNow = new Date(Date.now() + 5.5 * 60 * 60 * 1000);
  const y = istNow.getUTCFullYear();
  const m = istNow.getUTCMonth();
  const d = istNow.getUTCDate() + dayOffset;
  const startMs = Date.UTC(y, m, d, 0, 0, 0) - 5.5 * 60 * 60 * 1000;
  const endMs = startMs + 24 * 60 * 60 * 1000;
  return {
    startIso: new Date(startMs).toISOString(),
    endIso: new Date(endMs).toISOString(),
  };
}

function formatIst(iso: string | null | undefined): string {
  if (!iso) return "";
  return new Intl.DateTimeFormat("en-IN", {
    timeZone: "Asia/Kolkata",
    day: "2-digit",
    month: "short",
    hour: "2-digit",
    minute: "2-digit",
    hour12: true,
  }).format(new Date(iso));
}

function mapDeliveryRow(row: DeliveryRow): LiveDeliveryConsignment {
  const order = firstOrSingle(row.orders);
  const retailer = firstOrSingle(row.retailers);
  const items = order?.order_items ?? [];
  const cratesCount = items.reduce((sum, i) => sum + (i.crate_count || 0), 0);
  const itemsSummary = items
    .map((i) => `${i.product_name_snapshot} (${i.quantity})`)
    .join(", ");

  return {
    deliveryId: row.id,
    id: row.delivery_code,
    orderId: row.order_id,
    orderCode: order?.order_code ?? "",
    orderStatus: order?.order_status ?? "PLACED",
    retailerId: row.retailer_id,
    retailerName: retailer?.business_name ?? "Retailer",
    retailerPhone: retailer?.phone ?? "",
    deliveryAddress: order?.delivery_address ?? "",
    area: retailer?.area ?? "",
    driverName: row.driver_name ?? "",
    driverPhone: row.driver_phone ?? "",
    commonVanInfo: row.common_van_info || "",
    cratesCount: cratesCount > 0 ? cratesCount : 0,
    itemsSummary: itemsSummary || "No line items",
    orderTotal: Number(order?.total_payable) || 0,
    paymentMethod: order?.payment_method ?? "COD",
    deliveryStatus: row.delivery_status,
    scheduledSlot: row.scheduled_slot,
    deliveredAt: row.delivered_at ? formatIst(row.delivered_at) : undefined,
    failureReason: row.failure_reason ?? undefined,
    followUpAction: row.follow_up_action ?? undefined,
    dispatchNotes: row.dispatch_notes ?? undefined,
    createdAtFormatted: formatIst(row.created_at),
    updatedAtFormatted: formatIst(row.updated_at),
  };
}

export class SupabaseDeliveriesRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  async getRecentDrivers(): Promise<
    Array<{ name: string; phone: string; vanInfo: string }>
  > {
    const { data, error } = await this.supabase
      .from("deliveries")
      .select("driver_name, driver_phone, common_van_info, updated_at")
      .not("driver_name", "is", null)
      .order("updated_at", { ascending: false })
      .limit(50);

    if (error) throw new Error(error.message);

    const seen = new Set<string>();
    const drivers: Array<{ name: string; phone: string; vanInfo: string }> = [];
    for (const row of data ?? []) {
      const name = String(row.driver_name ?? "").trim();
      const phone = String(row.driver_phone ?? "").trim();
      const vanInfo = String(row.common_van_info ?? "").trim();
      if (!name) continue;
      const key = `${name.toLowerCase()}|${phone}`;
      if (seen.has(key)) continue;
      seen.add(key);
      drivers.push({ name, phone, vanInfo });
    }
    return drivers;
  }

  async listDeliveries(query: DeliveryListQuery): Promise<DeliveryListResult> {
    const cleanSearch = query.search?.trim() ?? "";
    let matchingRetailerIds: string[] = [];
    let matchingOrderIds: string[] = [];

    if (cleanSearch.length > 0) {
      const escaped = cleanSearch.replace(/[,%]/g, " ");
      const [retRes, ordRes] = await Promise.all([
        this.supabase
          .from("retailers")
          .select("id")
          .or(`business_name.ilike.%${escaped}%,phone.ilike.%${escaped}%,area.ilike.%${escaped}%`)
          .limit(50),
        this.supabase
          .from("orders")
          .select("id")
          .ilike("order_code", `%${escaped}%`)
          .limit(50),
      ]);
      if (retRes.error) throw new Error(retRes.error.message);
      if (ordRes.error) throw new Error(ordRes.error.message);
      matchingRetailerIds = (retRes.data ?? []).map((r) => r.id as string);
      matchingOrderIds = (ordRes.data ?? []).map((o) => o.id as string);
    }

    let dbQuery = this.supabase
      .from("deliveries")
      .select(
        `
        id, delivery_code, order_id, retailer_id, driver_name, driver_phone,
        common_van_info, delivery_status, scheduled_slot, dispatched_at,
        delivered_at, failure_reason, follow_up_action, dispatch_notes,
        created_at, updated_at,
        orders(id, order_code, order_status, payment_method, total_payable, delivery_address, order_items(product_name_snapshot, quantity, crate_count)),
        retailers(id, business_name, phone, area)
      `,
        { count: "exact" }
      );

    if (cleanSearch.length > 0) {
      const escaped = cleanSearch.replace(/[,%]/g, " ");
      const orParts = [
        `delivery_code.ilike.%${escaped}%`,
        `driver_name.ilike.%${escaped}%`,
        `driver_phone.ilike.%${escaped}%`,
      ];
      if (matchingRetailerIds.length > 0) {
        orParts.push(`retailer_id.in.(${matchingRetailerIds.join(",")})`);
      }
      if (matchingOrderIds.length > 0) {
        orParts.push(`order_id.in.(${matchingOrderIds.join(",")})`);
      }
      dbQuery = dbQuery.or(orParts.join(","));
    }

    if (query.status && query.status !== "all") {
      dbQuery = dbQuery.eq("delivery_status", query.status);
    }

    if (query.dateFilter === "today" || query.dateFilter === "yesterday") {
      const bounds = getIstDayBoundsUtc(query.dateFilter === "today" ? 0 : -1);
      dbQuery = dbQuery
        .gte("created_at", bounds.startIso)
        .lt("created_at", bounds.endIso);
    }

    dbQuery = dbQuery.order("created_at", {
      ascending: query.sortOrder === "oldest",
    });

    const from = Math.max(0, (query.page - 1) * query.pageSize);
    const to = from + query.pageSize - 1;
    dbQuery = dbQuery.range(from, to);

    const [delivRes, statsRes] = await Promise.all([
      dbQuery,
      this.supabase.from("deliveries").select("delivery_status"),
    ]);

    if (delivRes.error) throw new Error(delivRes.error.message);
    if (statsRes.error) throw new Error(statsRes.error.message);

    const stats: DeliveryDashboardStats = {
      total: 0,
      notAssigned: 0,
      assigned: 0,
      pickedUp: 0,
      outForDelivery: 0,
      delivered: 0,
      failed: 0,
    };

    for (const r of statsRes.data ?? []) {
      stats.total++;
      switch (r.delivery_status as DeliveryStatus) {
        case "NOT_ASSIGNED":
          stats.notAssigned++;
          break;
        case "ASSIGNED":
          stats.assigned++;
          break;
        case "PICKED_UP":
          stats.pickedUp++;
          break;
        case "OUT_FOR_DELIVERY":
          stats.outForDelivery++;
          break;
        case "DELIVERED":
          stats.delivered++;
          break;
        case "DELIVERY_FAILED":
          stats.failed++;
          break;
      }
    }

    return {
      deliveries: ((delivRes.data ?? []) as DeliveryRow[]).map(mapDeliveryRow),
      totalCount: delivRes.count ?? 0,
      stats,
    };
  }

  async getDeliveryHistory(deliveryId: string): Promise<DeliveryHistoryItem[]> {
    const { data, error } = await this.supabase
      .from("delivery_status_history")
      .select("id, from_status, to_status, title, description, note, actor_name, created_at")
      .eq("delivery_id", deliveryId)
      .order("created_at", { ascending: true });

    if (error) throw new Error(error.message);
    return (data ?? []).map((h) => ({
      id: h.id as string,
      fromStatus: (h.from_status as DeliveryStatus | null) ?? undefined,
      toStatus: h.to_status as DeliveryStatus,
      title: h.title as string,
      description: h.description as string,
      note: (h.note as string | null) ?? undefined,
      actorName: h.actor_name as string,
      timestamp: formatIst(h.created_at as string),
    }));
  }

  async assignDriver(
    orderId: string,
    driverName: string,
    driverPhone: string,
    commonVanInfo: string
  ): Promise<void> {
    const { error } = await this.supabase.rpc("assign_delivery_driver", {
      p_order_id: orderId,
      p_driver_name: driverName.trim(),
      p_driver_phone: driverPhone.trim(),
      p_common_van_info: commonVanInfo.trim() || "Yog Milk Delivery Van",
    });
    if (error) throw new Error(error.message);
  }

  async updateDeliveryStatus(
    deliveryId: string,
    newStatus: DeliveryStatus,
    payload?: {
      failureReason?: string;
      followUpAction?: string;
      notes?: string;
    }
  ): Promise<void> {
    const { error } = await this.supabase.rpc("update_delivery_status", {
      p_delivery_id: deliveryId,
      p_new_status: newStatus,
      p_failure_reason: payload?.failureReason?.trim() || null,
      p_follow_up_action: payload?.followUpAction?.trim() || null,
      p_notes: payload?.notes?.trim() || null,
    });
    if (error) throw new Error(error.message);
  }

  subscribeToDeliveries(onEvent: () => void): () => void {
    const channel = this.supabase
      .channel(nextRealtimeChannelName("admin-deliveries-live"))
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "deliveries" },
        () => onEvent()
      )
      .subscribe();

    return () => {
      this.supabase.removeChannel(channel);
    };
  }
}
