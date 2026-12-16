import { SupabaseClient } from "@supabase/supabase-js";
import { nextRealtimeChannelName } from "@/lib/supabase/realtime";
import {
  DeliveryStatus,
  Order,
  OrderItem,
  OrderStatus,
  OrderStatusHistoryItem,
  PaymentStatus,
} from "@/lib/contracts/order";

export interface OrderListQuery {
  page: number;
  pageSize: number;
  search?: string;
  status?: OrderStatus | "all";
  paymentStatus?: PaymentStatus | "all";
  deliveryStatus?: DeliveryStatus | "all";
  dateFilter?: "all" | "today" | "yesterday";
  sortOrder?: "newest" | "oldest" | "amount_desc" | "amount_asc";
}

export interface OrderTabCounts {
  all: number;
  placed: number;
  confirmed: number;
  processing: number;
  ready: number;
  out: number;
  delivered: number;
  cancelled: number;
  failed: number;
}

export interface OrderListResult {
  orders: Order[];
  totalCount: number;
  tabCounts: OrderTabCounts;
}

interface OrderRow {
  id: string;
  order_code: string;
  retailer_id: string;
  order_status: OrderStatus;
  payment_status: PaymentStatus;
  delivery_status: DeliveryStatus;
  payment_method: "COD" | "ONLINE" | "UPI" | "BANK_TRANSFER";
  subtotal: string | number;
  delivery_charge: string | number;
  total_payable: string | number;
  delivery_address: string;
  scheduled_slot: string;
  special_instructions: string | null;
  placed_at: string;
  delivered_at: string | null;
  retailers?:
    | {
        id: string;
        business_name: string;
        owner_name: string;
        phone: string;
        area: string;
        fssai_number: string | null;
      }
    | Array<{
        id: string;
        business_name: string;
        owner_name: string;
        phone: string;
        area: string;
        fssai_number: string | null;
      }>
    | null;
  order_items?: Array<{
    id: string;
    product_id: string;
    product_name_snapshot: string;
    pack_size_snapshot: string;
    quantity: number;
    crate_count: number;
    unit_price_snapshot: string | number;
    line_total: string | number;
    fat_percentage_snapshot: string | number | null;
    snf_percentage_snapshot: string | number | null;
    products?: { image_url: string | null } | Array<{ image_url: string | null }> | null;
  }>;
  order_status_history?: Array<{
    id: string;
    status_type: "ORDER" | "DELIVERY" | "PAYMENT";
    from_status: string | null;
    to_status: string;
    notes: string | null;
    actor_id: string | null;
    actor_name: string;
    created_at: string;
  }>;
  deliveries?:
    | {
        delivery_code: string;
        driver_name: string | null;
        driver_phone: string | null;
        common_van_info: string | null;
        dispatch_notes: string | null;
        failure_reason: string | null;
      }
    | Array<{
        delivery_code: string;
        driver_name: string | null;
        driver_phone: string | null;
        common_van_info: string | null;
        dispatch_notes: string | null;
        failure_reason: string | null;
      }>
    | null;
  invoices?:
    | { invoice_number: string }
    | Array<{ invoice_number: string }>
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

function mapOrderRow(row: OrderRow): Order {
  const retailer = firstOrSingle(row.retailers);
  const delivery = firstOrSingle(row.deliveries);
  const invoice = firstOrSingle(row.invoices);

  const placedDate = new Date(row.placed_at);
  const istFormatterDate = new Intl.DateTimeFormat("en-IN", {
    timeZone: "Asia/Kolkata",
    day: "2-digit",
    month: "short",
    year: "numeric",
  });
  const istFormatterTime = new Intl.DateTimeFormat("en-IN", {
    timeZone: "Asia/Kolkata",
    hour: "2-digit",
    minute: "2-digit",
    hour12: true,
  });

  const items: OrderItem[] = (row.order_items ?? []).map((item) => ({
    productId: item.product_id,
    productName: item.product_name_snapshot,
    packSize: item.pack_size_snapshot,
    quantity: item.quantity,
    crateCount: item.crate_count,
    unitPrice: Number(item.unit_price_snapshot) || 0,
    lineTotal: Number(item.line_total) || 0,
    fatPercentage:
      item.fat_percentage_snapshot !== null &&
      item.fat_percentage_snapshot !== undefined
        ? Number(item.fat_percentage_snapshot)
        : undefined,
    snfPercentage:
      item.snf_percentage_snapshot !== null &&
      item.snf_percentage_snapshot !== undefined
        ? Number(item.snf_percentage_snapshot)
        : undefined,
  }));

  const statusHistory: OrderStatusHistoryItem[] = [...(row.order_status_history ?? [])]
    .sort((a, b) => a.created_at.localeCompare(b.created_at))
    .map((h) => ({
      id: h.id,
      statusType: h.status_type,
      fromStatus: (h.from_status ?? undefined) as OrderStatusHistoryItem["fromStatus"],
      toStatus: h.to_status as OrderStatusHistoryItem["toStatus"],
      timestamp: new Intl.DateTimeFormat("en-IN", {
        timeZone: "Asia/Kolkata",
        day: "2-digit",
        month: "short",
        hour: "2-digit",
        minute: "2-digit",
        hour12: true,
      }).format(new Date(h.created_at)),
      adminId: h.actor_id ?? "system",
      adminName: h.actor_name,
      notes: h.notes ?? undefined,
    }));

  const totalCrates = items.reduce((sum, i) => sum + (i.crateCount || 0), 0);

  return {
    id: row.id,
    orderCode: row.order_code,
    consignmentId: delivery?.delivery_code,
    retailerId: row.retailer_id,
    retailerBusinessName: retailer?.business_name ?? "Retailer",
    retailerOwnerName: retailer?.owner_name,
    retailerPhone: retailer?.phone ?? "",
    retailerArea: retailer?.area ?? "",
    retailerFssai: retailer?.fssai_number ?? undefined,
    orderDate: istFormatterDate.format(placedDate),
    orderTime: istFormatterTime.format(placedDate),
    orderStatus: row.order_status,
    paymentStatus: row.payment_status,
    deliveryStatus: row.delivery_status,
    paymentMethod: row.payment_method,
    items,
    subtotal: Number(row.subtotal) || 0,
    deliveryCharge: Number(row.delivery_charge) || 0,
    totalPayable: Number(row.total_payable) || 0,
    deliveryAddress: row.delivery_address,
    deliveryDriverName: delivery?.driver_name ?? undefined,
    deliveryDriverPhone: delivery?.driver_phone ?? undefined,
    deliveryVehicleNumber: delivery?.common_van_info ?? undefined,
    crateCount: totalCrates,
    scheduledSlot: row.scheduled_slot,
    deliveredAt: row.delivered_at
      ? istFormatterDate.format(new Date(row.delivered_at))
      : undefined,
    invoiceNumber: invoice?.invoice_number,
    notes: row.special_instructions ?? undefined,
    deliveryNotes: delivery?.dispatch_notes ?? undefined,
    deliveryFailureReason: delivery?.failure_reason ?? undefined,
    statusHistory,
  };
}

export class SupabaseOrdersRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  async listOrders(query: OrderListQuery): Promise<OrderListResult> {
    const cleanSearch = query.search?.trim() ?? "";
    let matchingRetailerIds: string[] = [];

    if (cleanSearch.length > 0) {
      const escaped = cleanSearch.replace(/[,%]/g, " ");
      const { data: matchedRetailers, error: retErr } = await this.supabase
        .from("retailers")
        .select("id")
        .or(
          `business_name.ilike.%${escaped}%,owner_name.ilike.%${escaped}%,phone.ilike.%${escaped}%,area.ilike.%${escaped}%`
        )
        .limit(50);

      if (retErr) throw new Error(retErr.message);
      matchingRetailerIds = (matchedRetailers ?? []).map((r) => r.id as string);
    }

    let dbQuery = this.supabase
      .from("orders")
      .select(
        `
        id, order_code, retailer_id, order_status, payment_status, delivery_status,
        payment_method, subtotal, delivery_charge, total_payable, delivery_address,
        scheduled_slot, special_instructions, placed_at, delivered_at,
        retailers(id, business_name, owner_name, phone, area, fssai_number),
        order_items(id, product_id, product_name_snapshot, pack_size_snapshot, quantity, crate_count, unit_price_snapshot, line_total, fat_percentage_snapshot, snf_percentage_snapshot),
        deliveries(delivery_code, driver_name, driver_phone, common_van_info, dispatch_notes, failure_reason),
        invoices(invoice_number)
      `,
        { count: "exact" }
      );

    if (cleanSearch.length > 0) {
      const escaped = cleanSearch.replace(/[,%]/g, " ");
      if (matchingRetailerIds.length > 0) {
        dbQuery = dbQuery.or(
          `order_code.ilike.%${escaped}%,retailer_id.in.(${matchingRetailerIds.join(",")})`
        );
      } else {
        dbQuery = dbQuery.ilike("order_code", `%${escaped}%`);
      }
    }

    if (query.status && query.status !== "all") {
      dbQuery = dbQuery.eq("order_status", query.status);
    }
    if (query.paymentStatus && query.paymentStatus !== "all") {
      dbQuery = dbQuery.eq("payment_status", query.paymentStatus);
    }
    if (query.deliveryStatus && query.deliveryStatus !== "all") {
      dbQuery = dbQuery.eq("delivery_status", query.deliveryStatus);
    }
    if (query.dateFilter === "today" || query.dateFilter === "yesterday") {
      const bounds = getIstDayBoundsUtc(query.dateFilter === "today" ? 0 : -1);
      dbQuery = dbQuery
        .gte("placed_at", bounds.startIso)
        .lt("placed_at", bounds.endIso);
    }

    switch (query.sortOrder) {
      case "oldest":
        dbQuery = dbQuery.order("placed_at", { ascending: true });
        break;
      case "amount_desc":
        dbQuery = dbQuery.order("total_payable", { ascending: false });
        break;
      case "amount_asc":
        dbQuery = dbQuery.order("total_payable", { ascending: true });
        break;
      case "newest":
      default:
        dbQuery = dbQuery.order("placed_at", { ascending: false });
        break;
    }

    const from = Math.max(0, (query.page - 1) * query.pageSize);
    const to = from + query.pageSize - 1;
    dbQuery = dbQuery.range(from, to);

    const [ordersRes, countsRes] = await Promise.all([
      dbQuery,
      this.supabase.from("orders").select("order_status"),
    ]);

    if (ordersRes.error) throw new Error(ordersRes.error.message);
    if (countsRes.error) throw new Error(countsRes.error.message);

    const counts: OrderTabCounts = {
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

    for (const r of countsRes.data ?? []) {
      counts.all++;
      switch (r.order_status as OrderStatus) {
        case "PLACED":
          counts.placed++;
          break;
        case "CONFIRMED":
          counts.confirmed++;
          break;
        case "PROCESSING":
          counts.processing++;
          break;
        case "READY_FOR_DELIVERY":
          counts.ready++;
          break;
        case "OUT_FOR_DELIVERY":
          counts.out++;
          break;
        case "DELIVERED":
          counts.delivered++;
          break;
        case "CANCELLED":
          counts.cancelled++;
          break;
        case "DELIVERY_FAILED":
          counts.failed++;
          break;
      }
    }

    return {
      orders: ((ordersRes.data ?? []) as OrderRow[]).map(mapOrderRow),
      totalCount: ordersRes.count ?? 0,
      tabCounts: counts,
    };
  }

  async getOrderById(idOrCode: string): Promise<Order | null> {
    const isUuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(
      idOrCode
    );

    const { data, error } = await this.supabase
      .from("orders")
      .select(
        `
        id, order_code, retailer_id, order_status, payment_status, delivery_status,
        payment_method, subtotal, delivery_charge, total_payable, delivery_address,
        scheduled_slot, special_instructions, placed_at, delivered_at,
        retailers(id, business_name, owner_name, phone, area, fssai_number),
        order_items(id, product_id, product_name_snapshot, pack_size_snapshot, quantity, crate_count, unit_price_snapshot, line_total, fat_percentage_snapshot, snf_percentage_snapshot),
        order_status_history(id, status_type, from_status, to_status, notes, actor_id, actor_name, created_at),
        deliveries(delivery_code, driver_name, driver_phone, common_van_info, dispatch_notes, failure_reason),
        invoices(invoice_number)
      `
      )
      .eq(isUuid ? "id" : "order_code", idOrCode)
      .maybeSingle();

    if (error) throw new Error(error.message);
    if (!data) return null;
    return mapOrderRow(data as OrderRow);
  }

  async advanceOrderStatus(
    orderId: string,
    newStatus: OrderStatus,
    notes?: string
  ): Promise<void> {
    const { error } = await this.supabase.rpc("admin_advance_order_status", {
      p_order_id: orderId,
      p_new_status: newStatus,
      p_notes: notes?.trim() ? notes.trim() : null,
    });
    if (error) throw new Error(error.message);
  }

  async cancelOrder(orderId: string, reason: string): Promise<void> {
    const cleanReason = reason.trim();
    if (!cleanReason) {
      throw new Error("Cancellation reason is mandatory.");
    }
    const { error } = await this.supabase.rpc("cancel_order_atomic", {
      p_order_id: orderId,
      p_reason: cleanReason,
    });
    if (error) throw new Error(error.message);
  }

  subscribeToOrders(onOrderEvent: () => void): () => void {
    const channel = this.supabase
      .channel(nextRealtimeChannelName("admin-orders-live"))
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "orders" },
        () => {
          onOrderEvent();
        }
      )
      .subscribe();

    return () => {
      this.supabase.removeChannel(channel);
    };
  }
}
