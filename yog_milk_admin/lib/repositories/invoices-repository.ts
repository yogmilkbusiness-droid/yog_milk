import { SupabaseClient } from "@supabase/supabase-js";
import { nextRealtimeChannelName } from "@/lib/supabase/realtime";
import { CommercialInvoice } from "@/lib/contracts/invoice";
import { OrderItem, PaymentStatus } from "@/lib/contracts/order";
import { PaymentTransactionEntry } from "@/lib/repositories/payments-repository";
import { generateCommercialInvoicePdf } from "@/lib/utils/invoice-pdf";

export type InvoiceStatusFilter = "all" | "ISSUED" | "PAID" | "VOIDED";
export type InvoiceDateFilter = "all" | "today" | "yesterday" | "this_month";
export type InvoiceSortOrder = "newest" | "oldest" | "amount_desc" | "amount_asc";

export interface InvoiceListQuery {
  page: number;
  pageSize: number;
  search?: string;
  status?: InvoiceStatusFilter;
  retailerId?: string | "all";
  dateFilter?: InvoiceDateFilter;
  sortOrder?: InvoiceSortOrder;
}

export interface InvoiceDashboardStats {
  totalInvoices: number;
  issuedCount: number;
  paidCount: number;
  voidedCount: number;
  totalInvoicedAmount: number;
  totalCollectedAmount: number;
  totalBalanceDue: number;
  thisMonthCount: number;
  fssaiNumber: string;
  hubAddress: string;
}

export interface LiveCommercialInvoice extends CommercialInvoice {
  id: string;
  orderUuid: string;
  invoiceStatus: "ISSUED" | "PAID" | "VOIDED";
  liveOrderPaymentStatus: PaymentStatus;
  pdfStoragePath: string | null;
  supplierEmail?: string;
  supplierPhone?: string;
  supplierLegalName?: string;
  returnMemo?: string;
  createdAtIso: string;
}

export interface EligibleOrderForInvoice {
  orderId: string;
  orderCode: string;
  retailerId: string;
  retailerBusinessName: string;
  retailerArea: string;
  totalPayable: number;
  orderStatus: string;
  placedAt: string;
}

export interface InvoiceDetailResult {
  invoice: LiveCommercialInvoice;
  transactions: PaymentTransactionEntry[];
}

export interface InvoiceListResult {
  invoices: LiveCommercialInvoice[];
  totalCount: number;
  retailerOptions: Array<{ id: string; businessName: string }>;
  stats: InvoiceDashboardStats;
}

interface InvoiceRow {
  id: string;
  invoice_number: string;
  order_id: string;
  retailer_id: string;
  invoice_date: string;
  supplier_snapshot: Record<string, unknown> | null;
  retailer_snapshot: Record<string, unknown> | null;
  subtotal: string | number;
  delivery_fee: string | number;
  total_payable: string | number;
  amount_received: string | number;
  balance_due: string | number;
  status: "ISSUED" | "PAID" | "VOIDED";
  is_gst_exempt: boolean;
  pdf_storage_path: string | null;
  version: string;
  created_at: string;
  orders?:
    | {
        id: string;
        order_code: string;
        order_status: string;
        payment_method: "COD" | "ONLINE" | "UPI" | "BANK_TRANSFER";
        payment_status: PaymentStatus;
        amount_paid: string | number;
        scheduled_slot: string | null;
        delivery_address: string | null;
        deliveries?:
          | { delivery_code: string; common_van_info: string | null }
          | Array<{ delivery_code: string; common_van_info: string | null }>
          | null;
      }
    | Array<{
        id: string;
        order_code: string;
        order_status: string;
        payment_method: "COD" | "ONLINE" | "UPI" | "BANK_TRANSFER";
        payment_status: PaymentStatus;
        amount_paid: string | number;
        scheduled_slot: string | null;
        delivery_address: string | null;
        deliveries?:
          | { delivery_code: string; common_van_info: string | null }
          | Array<{ delivery_code: string; common_van_info: string | null }>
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
        fssai_number: string | null;
      }
    | Array<{
        id: string;
        business_name: string;
        owner_name: string;
        area: string;
        phone: string;
        fssai_number: string | null;
      }>
    | null;
  invoice_items?: Array<{
    id: string;
    product_id: string;
    product_name: string;
    pack_size: string;
    quantity: number;
    crate_count: number;
    unit_price: string | number;
    line_total: string | number;
  }>;
}

function firstOrSingle<T>(val: T | T[] | null | undefined): T | undefined {
  if (!val) return undefined;
  return Array.isArray(val) ? val[0] : val;
}

function toNumber(val: string | number | null | undefined): number {
  const num = Number(val ?? 0);
  return Number.isFinite(num) ? Math.round(num * 100) / 100 : 0;
}

function cleanConfigStr(val: string | null | undefined): string {
  const s = (val ?? "").trim();
  if (!s || s.toUpperCase() === "PENDING_CONFIGURATION") return "";
  return s;
}

function strVal(obj: Record<string, unknown> | null | undefined, key: string): string {
  if (!obj) return "";
  const v = obj[key];
  return typeof v === "string" ? cleanConfigStr(v) : "";
}

function getIstDateStrings(): { today: string; yesterday: string; monthPrefix: string } {
  const istNow = new Date(Date.now() + 5.5 * 60 * 60 * 1000);
  const today = istNow.toISOString().slice(0, 10);
  const yest = new Date(istNow.getTime() - 24 * 60 * 60 * 1000)
    .toISOString()
    .slice(0, 10);
  return {
    today,
    yesterday: yest,
    monthPrefix: today.slice(0, 7),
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

const INVOICE_SELECT = `
  id,
  invoice_number,
  order_id,
  retailer_id,
  invoice_date,
  supplier_snapshot,
  retailer_snapshot,
  subtotal,
  delivery_fee,
  total_payable,
  amount_received,
  balance_due,
  status,
  is_gst_exempt,
  pdf_storage_path,
  version,
  created_at,
  orders (
    id,
    order_code,
    order_status,
    payment_method,
    payment_status,
    amount_paid,
    scheduled_slot,
    delivery_address,
    deliveries (
      delivery_code,
      common_van_info
    )
  ),
  retailers (
    id,
    business_name,
    owner_name,
    area,
    phone,
    fssai_number
  ),
  invoice_items (
    id,
    product_id,
    product_name,
    pack_size,
    quantity,
    crate_count,
    unit_price,
    line_total
  )
`;

export function mapInvoiceRow(row: InvoiceRow): LiveCommercialInvoice {
  const order = firstOrSingle(row.orders);
  const retailer = firstOrSingle(row.retailers);
  const delivery = firstOrSingle(order?.deliveries);
  const sup = row.supplier_snapshot;
  const retSnap = row.retailer_snapshot;

  const items: OrderItem[] = (row.invoice_items ?? []).map((it) => ({
    productId: it.product_id,
    productName: it.product_name,
    packSize: it.pack_size,
    quantity: it.quantity,
    crateCount: it.crate_count,
    unitPrice: toNumber(it.unit_price),
    lineTotal: toNumber(it.line_total),
  }));

  const totalPayable = toNumber(row.total_payable);
  const amountReceived = toNumber(row.amount_received);
  const balanceDue = toNumber(row.balance_due);
  const mappedPaymentStatus: "PENDING" | "PAID" | "VOIDED" =
    row.status === "VOIDED"
      ? "VOIDED"
      : row.status === "PAID"
      ? "PAID"
      : "PENDING";

  return {
    id: row.id,
    invoiceNumber: row.invoice_number,
    invoiceDate: row.invoice_date,
    orderId: row.order_id,
    orderUuid: row.order_id,
    orderCode: order?.order_code ?? "—",
    firmName: "YOG MILK",
    firmTagline: "From Nature to Nourish You",
    firmAddress: strVal(sup, "address"),
    fssaiNumber: strVal(sup, "fssai"),
    supplierEmail: strVal(sup, "email") || undefined,
    supplierPhone: strVal(sup, "phone") || undefined,
    supplierLegalName: strVal(sup, "legal_entity_name") || undefined,
    retailerId: row.retailer_id,
    retailerBusinessName:
      strVal(retSnap, "business_name") ||
      retailer?.business_name ||
      "Unknown Retailer",
    retailerOwnerName:
      strVal(retSnap, "owner_name") || retailer?.owner_name || "",
    retailerAddress:
      strVal(retSnap, "address") ||
      strVal(retSnap, "full_address") ||
      order?.delivery_address ||
      "",
    retailerArea: strVal(retSnap, "area") || retailer?.area || "—",
    retailerPhone: strVal(retSnap, "phone") || retailer?.phone || "",
    retailerFssai:
      strVal(retSnap, "fssai_number") || retailer?.fssai_number || undefined,
    items,
    subtotal: toNumber(row.subtotal),
    deliveryCharge: toNumber(row.delivery_fee),
    totalPayable,
    amountReceived,
    balanceDue,
    paymentMethod: order?.payment_method ?? "COD",
    paymentStatus: mappedPaymentStatus,
    invoiceStatus: row.status,
    liveOrderPaymentStatus: order?.payment_status ?? "PENDING",
    isGstExempt: true,
    billTitle: "Commercial Invoice / Delivery Memo",
    version: row.version || "v1 (Original)",
    dispatchRouteName: delivery?.common_van_info || delivery?.delivery_code || undefined,
    dispatchSlot: order?.scheduled_slot || undefined,
    pdfStoragePath: row.pdf_storage_path,
    createdAtIso: row.created_at,
  };
}

export class SupabaseInvoicesRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  async listInvoices(query: InvoiceListQuery): Promise<InvoiceListResult> {
    const { today, yesterday, monthPrefix } = getIstDateStrings();

    const [
      { data: statsRows, error: statsError },
      { data: retailersRows, error: retError },
      { data: businessInfo },
    ] = await Promise.all([
      this.supabase
        .from("invoices")
        .select("status, total_payable, amount_received, balance_due, invoice_date"),
      this.supabase
        .from("retailers")
        .select("id, business_name")
        .order("business_name", { ascending: true })
        .limit(200),
      this.supabase.rpc("get_public_business_info").maybeSingle(),
    ]);

    if (statsError) throw new Error(statsError.message);
    if (retError) throw new Error(retError.message);

    let totalInvoices = 0;
    let issuedCount = 0;
    let paidCount = 0;
    let voidedCount = 0;
    let totalInvoicedAmount = 0;
    let totalCollectedAmount = 0;
    let totalBalanceDue = 0;
    let thisMonthCount = 0;

    for (const r of statsRows ?? []) {
      totalInvoices += 1;
      const st = r.status as "ISSUED" | "PAID" | "VOIDED";
      if (st === "ISSUED") issuedCount += 1;
      if (st === "PAID") paidCount += 1;
      if (st === "VOIDED") voidedCount += 1;
      if (st !== "VOIDED") {
        totalInvoicedAmount += toNumber(r.total_payable);
        totalCollectedAmount += toNumber(r.amount_received);
        totalBalanceDue += toNumber(r.balance_due);
      }
      if (typeof r.invoice_date === "string" && r.invoice_date.startsWith(monthPrefix)) {
        thisMonthCount += 1;
      }
    }

    const biz = (businessInfo ?? {}) as {
      fssai_license_number?: string;
      central_hub_address?: string;
    };

    // Build filtered + paginated query
    const trimmedSearch = query.search?.trim() ?? "";
    let matchingOrderIds: string[] = [];
    let matchingRetailerIds: string[] = [];

    if (trimmedSearch.length > 0) {
      const clean = trimmedSearch.replace(/[%_,]/g, "");
      const pattern = `%${clean}%`;
      const [{ data: orderMatches }, { data: retailerMatches }] = await Promise.all([
        this.supabase.from("orders").select("id").ilike("order_code", pattern).limit(50),
        this.supabase
          .from("retailers")
          .select("id")
          .or(`business_name.ilike.${pattern},area.ilike.${pattern},owner_name.ilike.${pattern}`)
          .limit(50),
      ]);
      matchingOrderIds = (orderMatches ?? []).map((o) => o.id as string);
      matchingRetailerIds = (retailerMatches ?? []).map((r) => r.id as string);
    }

    let req = this.supabase
      .from("invoices")
      .select(INVOICE_SELECT, { count: "exact" });

    if (query.status && query.status !== "all") {
      req = req.eq("status", query.status);
    }

    if (query.retailerId && query.retailerId !== "all") {
      req = req.eq("retailer_id", query.retailerId);
    }

    if (query.dateFilter === "today") {
      req = req.eq("invoice_date", today);
    } else if (query.dateFilter === "yesterday") {
      req = req.eq("invoice_date", yesterday);
    } else if (query.dateFilter === "this_month") {
      req = req.gte("invoice_date", `${monthPrefix}-01`);
    }

    if (trimmedSearch.length > 0) {
      const clean = trimmedSearch.replace(/[%_,]/g, "");
      const orClauses = [`invoice_number.ilike.%${clean}%`];
      if (matchingOrderIds.length > 0) {
        orClauses.push(`order_id.in.(${matchingOrderIds.join(",")})`);
      }
      if (matchingRetailerIds.length > 0) {
        orClauses.push(`retailer_id.in.(${matchingRetailerIds.join(",")})`);
      }
      req = req.or(orClauses.join(","));
    }

    if (query.sortOrder === "oldest") {
      req = req.order("created_at", { ascending: true });
    } else if (query.sortOrder === "amount_desc") {
      req = req.order("total_payable", { ascending: false });
    } else if (query.sortOrder === "amount_asc") {
      req = req.order("total_payable", { ascending: true });
    } else {
      req = req.order("created_at", { ascending: false });
    }

    const from = Math.max(0, (query.page - 1) * query.pageSize);
    const to = from + query.pageSize - 1;
    const { data: rows, count, error: listError } = await req.range(from, to);

    if (listError) throw new Error(listError.message);

    return {
      invoices: ((rows ?? []) as unknown as InvoiceRow[]).map(mapInvoiceRow),
      totalCount: count ?? 0,
      retailerOptions: (retailersRows ?? []).map((r) => ({
        id: r.id as string,
        businessName: r.business_name as string,
      })),
      stats: {
        totalInvoices,
        issuedCount,
        paidCount,
        voidedCount,
        totalInvoicedAmount: Math.round(totalInvoicedAmount * 100) / 100,
        totalCollectedAmount: Math.round(totalCollectedAmount * 100) / 100,
        totalBalanceDue: Math.round(totalBalanceDue * 100) / 100,
        thisMonthCount,
        fssaiNumber: cleanConfigStr(biz.fssai_license_number),
        hubAddress: cleanConfigStr(biz.central_hub_address),
      },
    };
  }

  async getInvoiceDetail(invoiceId: string): Promise<InvoiceDetailResult> {
    const { data: row, error } = await this.supabase
      .from("invoices")
      .select(INVOICE_SELECT)
      .eq("id", invoiceId)
      .single();

    if (error) throw new Error(error.message);

    const invoice = mapInvoiceRow(row as unknown as InvoiceRow);

    const [{ data: txRows, error: txErr }, { data: biz }] = await Promise.all([
      this.supabase
        .from("payment_transactions")
        .select(
          "id, tx_type, amount, payment_method, tx_status, receipt_number, provider_payment_id, recorded_by_admin_name, notes, created_at"
        )
        .eq("order_id", invoice.orderUuid)
        .order("created_at", { ascending: false }),
      this.supabase.rpc("get_public_business_info").maybeSingle(),
    ]);

    if (txErr) throw new Error(txErr.message);

    const bizInfo = (biz ?? {}) as { invoice_return_memo?: string };
    invoice.returnMemo = bizInfo.invoice_return_memo;

    const transactions: PaymentTransactionEntry[] = (txRows ?? []).map((tx) => ({
      id: tx.id as string,
      txType: tx.tx_type as "PAYMENT" | "REFUND",
      amount: toNumber(tx.amount as string | number),
      paymentMethod: tx.payment_method as "COD" | "ONLINE" | "UPI" | "BANK_TRANSFER",
      txStatus: tx.tx_status as PaymentStatus,
      receiptNumber: (tx.receipt_number as string | null) ?? undefined,
      providerPaymentId: (tx.provider_payment_id as string | null) ?? undefined,
      recordedByAdminName: (tx.recorded_by_admin_name as string | null) ?? undefined,
      notes: (tx.notes as string | null) ?? undefined,
      createdAt: formatIstDateTime(tx.created_at as string),
    }));

    return { invoice, transactions };
  }

  async listEligibleOrdersWithoutInvoice(): Promise<EligibleOrderForInvoice[]> {
    const [{ data: orderRows, error: ordErr }, { data: invRows, error: invErr }] =
      await Promise.all([
        this.supabase
          .from("orders")
          .select(
            "id, order_code, retailer_id, total_payable, order_status, placed_at, retailers ( business_name, area )"
          )
          .neq("order_status", "CANCELLED")
          .order("placed_at", { ascending: false })
          .limit(100),
        this.supabase.from("invoices").select("order_id"),
      ]);

    if (ordErr) throw new Error(ordErr.message);
    if (invErr) throw new Error(invErr.message);

    const invoicedOrderIds = new Set((invRows ?? []).map((r) => r.order_id as string));

    return (orderRows ?? [])
      .filter((o) => !invoicedOrderIds.has(o.id as string))
      .map((o) => {
        const ret = firstOrSingle(
          o.retailers as
            | { business_name: string; area: string }
            | Array<{ business_name: string; area: string }>
            | null
        );
        return {
          orderId: o.id as string,
          orderCode: o.order_code as string,
          retailerId: o.retailer_id as string,
          retailerBusinessName: ret?.business_name ?? "Unknown Retailer",
          retailerArea: ret?.area ?? "—",
          totalPayable: toNumber(o.total_payable as string | number),
          orderStatus: o.order_status as string,
          placedAt: formatIstDateTime(o.placed_at as string),
        };
      });
  }

  async generateInvoiceForOrder(orderId: string): Promise<{
    invoiceId: string;
    invoiceNumber: string;
    alreadyExists: boolean;
  }> {
    const { data, error } = await this.supabase.rpc("admin_generate_invoice_for_order", {
      p_order_id: orderId,
    });
    if (error) throw new Error(error.message);
    const res = (data ?? {}) as {
      invoice_id?: string;
      invoice_number?: string;
      already_exists?: boolean;
    };
    return {
      invoiceId: res.invoice_id ?? "",
      invoiceNumber: res.invoice_number ?? "",
      alreadyExists: Boolean(res.already_exists),
    };
  }

  async archivePdfToPrivateStorage(invoice: LiveCommercialInvoice): Promise<string> {
    const pdfBlob = generateCommercialInvoicePdf({
      ...invoice,
      invoiceStatus: invoice.invoiceStatus,
      returnMemo: invoice.returnMemo,
    });

    const storagePath = `${invoice.retailerId}/${invoice.invoiceNumber}.pdf`;
    const { error: uploadError } = await this.supabase.storage
      .from("invoices")
      .upload(storagePath, pdfBlob, {
        contentType: "application/pdf",
        upsert: true,
      });

    if (uploadError) {
      throw new Error(`PDF upload failed: ${uploadError.message}`);
    }

    const { error: attachError } = await this.supabase.rpc("admin_attach_invoice_pdf", {
      p_invoice_id: invoice.id,
      p_pdf_storage_path: storagePath,
    });

    if (attachError) {
      throw new Error(`Failed to link PDF path: ${attachError.message}`);
    }

    return storagePath;
  }

  async getSignedPdfUrl(pdfStoragePath: string): Promise<string> {
    const { data, error } = await this.supabase.storage
      .from("invoices")
      .createSignedUrl(pdfStoragePath, 300);

    if (error || !data?.signedUrl) {
      throw new Error(error?.message || "Failed to generate signed PDF URL.");
    }
    return data.signedUrl;
  }

  subscribeToInvoiceUpdates(onChange: () => void): () => void {
    const channel = this.supabase
      .channel(nextRealtimeChannelName("admin-invoices-orders-sync"))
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
