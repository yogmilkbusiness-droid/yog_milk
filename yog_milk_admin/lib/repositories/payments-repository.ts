import { SupabaseClient } from "@supabase/supabase-js";
import { nextRealtimeChannelName } from "@/lib/supabase/realtime";
import { PaymentRecord, RecordCashPaymentParams } from "@/lib/contracts/payment";
import { PaymentStatus } from "@/lib/contracts/order";

export type PaymentMethodFilter = "all" | "COD" | "ONLINE" | "UPI" | "BANK_TRANSFER";
export type PaymentStatusTab =
  | "all"
  | "paid"
  | "pending"
  | "partially_paid"
  | "processing"
  | "refunded"
  | "failed";

export interface PaymentListQuery {
  page: number;
  pageSize: number;
  search?: string;
  statusTab?: PaymentStatusTab;
  methodFilter?: PaymentMethodFilter;
  dateFilter?: "all" | "today" | "yesterday";
}

export interface PaymentTabCounts {
  all: number;
  paid: number;
  pending: number;
  partiallyPaid: number;
  processing: number;
  refunded: number;
  failed: number;
}

export interface PaymentDashboardStats {
  pendingAmount: number;
  pendingCount: number;
  settledTodayAmount: number;
  settledTodayCount: number;
  processingCount: number;
  blockedAccountsCount: number;
  tabCounts: PaymentTabCounts;
}

export interface PaymentTransactionEntry {
  id: string;
  txType: "PAYMENT" | "REFUND";
  amount: number;
  paymentMethod: "COD" | "ONLINE" | "UPI" | "BANK_TRANSFER";
  txStatus: PaymentStatus;
  receiptNumber?: string;
  providerPaymentId?: string;
  recordedByAdminName?: string;
  notes?: string;
  createdAt: string;
}

export interface LivePaymentRecord extends PaymentRecord {
  paymentUuid: string;
  orderTotal: number;
  amountReceived: number;
  remainingBalance: number;
  orderStatus: string;
  verifiedAt?: string;
  createdAtIso: string;
}

export interface PaymentDetailResult {
  payment: LivePaymentRecord;
  transactions: PaymentTransactionEntry[];
}

export interface PaymentListResult {
  payments: LivePaymentRecord[];
  totalCount: number;
  pendingPayments: LivePaymentRecord[];
  stats: PaymentDashboardStats;
}

interface PaymentRow {
  id: string;
  payment_code: string;
  order_id: string;
  retailer_id: string;
  amount: string | number;
  amount_received: string | number;
  payment_method: "COD" | "ONLINE" | "UPI" | "BANK_TRANSFER";
  payment_status: PaymentStatus;
  provider_order_id: string | null;
  provider_payment_id: string | null;
  receipt_number: string | null;
  recorded_by_admin_id: string | null;
  recorded_by_admin_name: string | null;
  failure_reason: string | null;
  notes: string | null;
  verified_at: string | null;
  created_at: string;
  updated_at: string;
  orders?:
    | {
        id: string;
        order_code: string;
        order_status: string;
        total_payable: string | number;
        amount_paid: string | number;
        placed_at: string;
        deliveries?:
          | { delivery_code: string }
          | Array<{ delivery_code: string }>
          | null;
      }
    | Array<{
        id: string;
        order_code: string;
        order_status: string;
        total_payable: string | number;
        amount_paid: string | number;
        placed_at: string;
        deliveries?:
          | { delivery_code: string }
          | Array<{ delivery_code: string }>
          | null;
      }>
    | null;
  retailers?:
    | {
        id: string;
        business_name: string;
        owner_name: string;
        area: string;
        phone: string;
        has_pending_payment_block: boolean;
      }
    | Array<{
        id: string;
        business_name: string;
        owner_name: string;
        area: string;
        phone: string;
        has_pending_payment_block: boolean;
      }>
    | null;
}

interface TransactionRow {
  id: string;
  tx_type: "PAYMENT" | "REFUND";
  amount: string | number;
  payment_method: "COD" | "ONLINE" | "UPI" | "BANK_TRANSFER";
  tx_status: PaymentStatus;
  receipt_number: string | null;
  provider_payment_id: string | null;
  recorded_by_admin_name: string | null;
  notes: string | null;
  created_at: string;
}

function firstOrSingle<T>(val: T | T[] | null | undefined): T | undefined {
  if (!val) return undefined;
  return Array.isArray(val) ? val[0] : val;
}

function toNumber(val: string | number | null | undefined): number {
  const num = Number(val ?? 0);
  return Number.isFinite(num) ? Math.round(num * 100) / 100 : 0;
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

function formatIstDateTime(iso: string | null | undefined): string {
  if (!iso) return "—";
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return iso;
  return d.toLocaleString("en-IN", {
    timeZone: "Asia/Kolkata",
    day: "2-digit",
    month: "short",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
    hour12: true,
  });
}

function computeOverdueDays(createdAtIso: string): number {
  const createdMs = new Date(createdAtIso).getTime();
  if (Number.isNaN(createdMs)) return 1;
  const diffDays = Math.floor((Date.now() - createdMs) / (24 * 60 * 60 * 1000));
  return Math.max(1, diffDays + 1);
}

const PAYMENT_SELECT = `
  id,
  payment_code,
  order_id,
  retailer_id,
  amount,
  amount_received,
  payment_method,
  payment_status,
  provider_order_id,
  provider_payment_id,
  receipt_number,
  recorded_by_admin_id,
  recorded_by_admin_name,
  failure_reason,
  notes,
  verified_at,
  created_at,
  updated_at,
  orders (
    id,
    order_code,
    order_status,
    total_payable,
    amount_paid,
    placed_at,
    deliveries (
      delivery_code
    )
  ),
  retailers (
    id,
    business_name,
    owner_name,
    area,
    phone,
    has_pending_payment_block
  )
`;

function mapPaymentRow(row: PaymentRow): LivePaymentRecord {
  const order = firstOrSingle(row.orders);
  const retailer = firstOrSingle(row.retailers);
  const delivery = firstOrSingle(order?.deliveries);

  const orderTotal = toNumber(order?.total_payable ?? row.amount);
  const amountReceived = toNumber(order?.amount_paid ?? row.amount_received);
  const remainingBalance = Math.max(0, Math.round((orderTotal - amountReceived) * 100) / 100);

  return {
    id: row.payment_code,
    paymentUuid: row.id,
    orderId: row.order_id,
    orderCode: order?.order_code ?? "—",
    consignmentId: delivery?.delivery_code,
    retailerId: row.retailer_id,
    retailerBusinessName: retailer?.business_name ?? "Unknown Retailer",
    retailerOwnerName: retailer?.owner_name,
    retailerArea: retailer?.area ?? "—",
    retailerPhone: retailer?.phone,
    amount: toNumber(row.amount),
    orderTotal,
    amountReceived,
    remainingBalance,
    orderStatus: order?.order_status ?? "PLACED",
    paymentMethod: row.payment_method,
    paymentStatus: row.payment_status,
    recordedByAdminId: row.recorded_by_admin_id ?? undefined,
    recordedByAdminName: row.recorded_by_admin_name ?? undefined,
    receiptNumber: row.receipt_number ?? undefined,
    transactionReference: row.provider_payment_id ?? undefined,
    recordedAt: formatIstDateTime(row.verified_at ?? row.created_at),
    verifiedAt: row.verified_at ? formatIstDateTime(row.verified_at) : undefined,
    createdAtIso: row.created_at,
    notes: row.notes ?? undefined,
    overdueDays:
      row.payment_status === "PENDING" || row.payment_status === "PARTIALLY_PAID"
        ? computeOverdueDays(row.created_at)
        : undefined,
    hasPendingPaymentBlock: retailer?.has_pending_payment_block ?? false,
  };
}

export class SupabasePaymentsRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  async listPayments(query: PaymentListQuery): Promise<PaymentListResult> {
    const { startIso: todayStart, endIso: todayEnd } = getIstDayBoundsUtc(0);

    // 1. Fetch summary metrics & status counts directly from Supabase
    const [
      { data: allStatsRows, error: statsError },
      { data: pendingRows, error: pendingError },
      { count: blockedCount, error: blockedError },
    ] = await Promise.all([
      this.supabase
        .from("payments")
        .select("payment_status, amount, amount_received, verified_at, created_at"),
      this.supabase
        .from("payments")
        .select(PAYMENT_SELECT)
        .in("payment_status", ["PENDING", "PARTIALLY_PAID"])
        .order("created_at", { ascending: true })
        .limit(50),
      this.supabase
        .from("retailers")
        .select("id", { count: "exact", head: true })
        .eq("has_pending_payment_block", true),
    ]);

    if (statsError) throw new Error(statsError.message);
    if (pendingError) throw new Error(pendingError.message);
    if (blockedError) throw new Error(blockedError.message);

    const tabCounts: PaymentTabCounts = {
      all: 0,
      paid: 0,
      pending: 0,
      partiallyPaid: 0,
      processing: 0,
      refunded: 0,
      failed: 0,
    };
    let pendingAmount = 0;
    let pendingCount = 0;
    let settledTodayAmount = 0;
    let settledTodayCount = 0;

    for (const row of allStatsRows ?? []) {
      tabCounts.all += 1;
      const status = row.payment_status as PaymentStatus;
      if (status === "PAID") tabCounts.paid += 1;
      if (status === "PENDING") tabCounts.pending += 1;
      if (status === "PARTIALLY_PAID") tabCounts.partiallyPaid += 1;
      if (status === "PROCESSING") tabCounts.processing += 1;
      if (status === "REFUNDED") tabCounts.refunded += 1;
      if (status === "FAILED") tabCounts.failed += 1;

      if (status === "PENDING" || status === "PARTIALLY_PAID") {
        const amt = toNumber(row.amount);
        const rec = toNumber(row.amount_received);
        pendingAmount += Math.max(0, amt - rec);
        pendingCount += 1;
      }

      if (status === "PAID" || status === "PARTIALLY_PAID") {
        const refTs = row.verified_at ?? row.created_at;
        if (refTs >= todayStart && refTs < todayEnd) {
          settledTodayAmount += toNumber(row.amount_received || row.amount);
          settledTodayCount += 1;
        }
      }
    }

    const pendingPayments = ((pendingRows ?? []) as unknown as PaymentRow[])
      .map(mapPaymentRow)
      .filter((p) => p.remainingBalance > 0);

    // 2. Build paginated & filtered query
    let matchingOrderIds: string[] = [];
    let matchingRetailerIds: string[] = [];
    const trimmedSearch = query.search?.trim() ?? "";

    if (trimmedSearch.length > 0) {
      const pattern = `%${trimmedSearch.replace(/[%_,]/g, "")}%`;
      const [{ data: orderMatches }, { data: retailerMatches }] = await Promise.all([
        this.supabase.from("orders").select("id").ilike("order_code", pattern).limit(50),
        this.supabase
          .from("retailers")
          .select("id")
          .or(`business_name.ilike.${pattern},area.ilike.${pattern},owner_name.ilike.${pattern}`)
          .limit(50),
      ]);
      matchingOrderIds = (orderMatches ?? []).map((r) => r.id as string);
      matchingRetailerIds = (retailerMatches ?? []).map((r) => r.id as string);
    }

    let listReq = this.supabase
      .from("payments")
      .select(PAYMENT_SELECT, { count: "exact" });

    if (query.statusTab && query.statusTab !== "all") {
      const statusMap: Record<Exclude<PaymentStatusTab, "all">, PaymentStatus> = {
        paid: "PAID",
        pending: "PENDING",
        partially_paid: "PARTIALLY_PAID",
        processing: "PROCESSING",
        refunded: "REFUNDED",
        failed: "FAILED",
      };
      listReq = listReq.eq("payment_status", statusMap[query.statusTab]);
    }

    if (query.methodFilter && query.methodFilter !== "all") {
      listReq = listReq.eq("payment_method", query.methodFilter);
    }

    if (query.dateFilter === "today") {
      const bounds = getIstDayBoundsUtc(0);
      listReq = listReq.gte("created_at", bounds.startIso).lt("created_at", bounds.endIso);
    } else if (query.dateFilter === "yesterday") {
      const bounds = getIstDayBoundsUtc(-1);
      listReq = listReq.gte("created_at", bounds.startIso).lt("created_at", bounds.endIso);
    }

    if (trimmedSearch.length > 0) {
      const clean = trimmedSearch.replace(/[%_,]/g, "");
      const orClauses = [
        `payment_code.ilike.%${clean}%`,
        `receipt_number.ilike.%${clean}%`,
        `provider_payment_id.ilike.%${clean}%`,
      ];
      if (matchingOrderIds.length > 0) {
        orClauses.push(`order_id.in.(${matchingOrderIds.join(",")})`);
      }
      if (matchingRetailerIds.length > 0) {
        orClauses.push(`retailer_id.in.(${matchingRetailerIds.join(",")})`);
      }
      listReq = listReq.or(orClauses.join(","));
    }

    const from = Math.max(0, (query.page - 1) * query.pageSize);
    const to = from + query.pageSize - 1;

    const { data: listRows, count, error: listError } = await listReq
      .order("created_at", { ascending: false })
      .range(from, to);

    if (listError) throw new Error(listError.message);

    return {
      payments: ((listRows ?? []) as unknown as PaymentRow[]).map(mapPaymentRow),
      totalCount: count ?? 0,
      pendingPayments,
      stats: {
        pendingAmount: Math.round(pendingAmount * 100) / 100,
        pendingCount,
        settledTodayAmount: Math.round(settledTodayAmount * 100) / 100,
        settledTodayCount,
        processingCount: tabCounts.processing,
        blockedAccountsCount: blockedCount ?? 0,
        tabCounts,
      },
    };
  }

  async getPaymentDetail(paymentUuid: string): Promise<PaymentDetailResult> {
    const [{ data: paymentRow, error: paymentErr }, { data: txRows, error: txErr }] =
      await Promise.all([
        this.supabase
          .from("payments")
          .select(PAYMENT_SELECT)
          .eq("id", paymentUuid)
          .single(),
        this.supabase
          .from("payment_transactions")
          .select(
            "id, tx_type, amount, payment_method, tx_status, receipt_number, provider_payment_id, recorded_by_admin_name, notes, created_at"
          )
          .eq("payment_id", paymentUuid)
          .order("created_at", { ascending: false }),
      ]);

    if (paymentErr) throw new Error(paymentErr.message);
    if (txErr) throw new Error(txErr.message);

    const transactions: PaymentTransactionEntry[] = (
      (txRows ?? []) as TransactionRow[]
    ).map((tx) => ({
      id: tx.id,
      txType: tx.tx_type,
      amount: toNumber(tx.amount),
      paymentMethod: tx.payment_method,
      txStatus: tx.tx_status,
      receiptNumber: tx.receipt_number ?? undefined,
      providerPaymentId: tx.provider_payment_id ?? undefined,
      recordedByAdminName: tx.recorded_by_admin_name ?? undefined,
      notes: tx.notes ?? undefined,
      createdAt: formatIstDateTime(tx.created_at),
    }));

    return {
      payment: mapPaymentRow(paymentRow as unknown as PaymentRow),
      transactions,
    };
  }

  async recordManualPayment(
    params: RecordCashPaymentParams
  ): Promise<{ orderCode: string; paymentCode: string; paymentStatus: PaymentStatus; amountPaid: number }> {
    const { data, error } = await this.supabase.rpc("record_manual_payment", {
      p_order_id: params.orderId,
      p_amount: params.amountCollected,
      p_payment_method: params.paymentMethod,
      p_receipt_number: params.receiptNumber ?? "",
      p_notes: params.notes ?? null,
    });

    if (error) {
      throw new Error(error.message);
    }

    const res = (data ?? {}) as {
      order_code?: string;
      payment_code?: string;
      payment_status?: PaymentStatus;
      amount_paid?: number;
    };

    return {
      orderCode: res.order_code ?? "",
      paymentCode: res.payment_code ?? "",
      paymentStatus: res.payment_status ?? "PAID",
      amountPaid: toNumber(res.amount_paid),
    };
  }

  subscribeToPaymentUpdates(onChange: () => void): () => void {
    const channel = this.supabase
      .channel(nextRealtimeChannelName("admin-payments-orders-sync"))
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "orders" },
        () => {
          onChange();
        }
      )
      .subscribe();

    return () => {
      void this.supabase.removeChannel(channel);
    };
  }
}
