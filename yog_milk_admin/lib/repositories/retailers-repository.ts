import { SupabaseClient } from "@supabase/supabase-js";
import {
  LiveRetailerDeliverySummary,
  LiveRetailerDetail,
  LiveRetailerInvoiceSummary,
  LiveRetailerOrderSummary,
  LiveRetailerPaymentSummary,
  LiveRetailerRecord,
  LiveRetailersRepository,
  Retailer360SummaryRow,
  RetailerAddress,
  RetailerAddressRow,
  RetailerApprovalStatus,
  RetailerDocument,
  RetailerDocumentRow,
  RetailerInfoUpdateInput,
  RetailerRow,
  RetailerScopedPage,
  RetailerTimelineEvent,
  RetailerTimelineEventRow,
  VerifyRetailerDocumentResult,
} from "@/lib/contracts/retailer";

export type RetailersErrorCode =
  | "UNAUTHENTICATED"
  | "FORBIDDEN"
  | "NOT_FOUND"
  | "VALIDATION_ERROR"
  | "CONFLICT"
  | "NETWORK_ERROR"
  | "DATABASE_ERROR";

export class RetailersError extends Error {
  public readonly code: RetailersErrorCode;

  constructor(code: RetailersErrorCode, message: string) {
    super(message);
    this.name = "RetailersError";
    this.code = code;
  }
}

function formatMoneyString(value: string | number | null | undefined): string {
  if (value === null || value === undefined) return "0.00";
  const raw = typeof value === "number" ? value.toFixed(2) : String(value).trim();
  const match = raw.match(/^(-?\d+)(?:\.(\d+))?$/);
  if (!match) return "0.00";
  return `${match[1]}.${(match[2] ?? "").padEnd(2, "0").slice(0, 2)}`;
}

function mapSummaryAndRow(
  row: RetailerRow,
  summary?: Retailer360SummaryRow
): LiveRetailerRecord {
  return {
    id: row.id,
    userId: row.user_id,
    accountCode: row.account_code,
    businessName: row.business_name,
    ownerName: row.owner_name,
    phone: row.phone,
    email: row.email,
    businessType: row.business_type,
    fssaiNumber: row.fssai_number,
    shopAddress: row.shop_address,
    city: row.city,
    district: row.district,
    state: row.state,
    pincode: row.pincode,
    area: row.area,
    deliveryAddress: row.delivery_address,
    boothNumber: row.booth_number,
    approvalStatus: row.approval_status,
    holdReason: row.hold_reason,
    hasPendingPaymentBlock: row.has_pending_payment_block,
    deliverySlot: row.delivery_slot,
    dailyMilkDemandLiters: Number(row.daily_milk_demand_liters) || 0,
    registeredAt: row.registered_at,
    verifiedAt: row.verified_at,
    verifiedBy: row.verified_by,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
    totalOrdersCount: Number(summary?.total_orders_count ?? 0),
    deliveredOrdersCount: Number(summary?.delivered_orders_count ?? 0),
    totalBilledValue: formatMoneyString(summary?.total_billed_value),
    totalPaymentsReceived: formatMoneyString(summary?.total_payments_received),
    outstandingBalance: formatMoneyString(summary?.outstanding_balance),
  };
}

function mapAddressRow(row: RetailerAddressRow): RetailerAddress {
  return {
    id: row.id,
    retailerId: row.retailer_id,
    title: row.title,
    businessName: row.business_name,
    street: row.street,
    area: row.area,
    city: row.city,
    pincode: row.pincode,
    dropInstructions: row.drop_instructions,
    contactPerson: row.contact_person,
    contactPhone: row.contact_phone,
    isDefault: row.is_default,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function mapDocumentRow(row: RetailerDocumentRow): RetailerDocument {
  return {
    id: row.id,
    title: row.title,
    documentType: row.document_type,
    fileNumber: row.file_number ?? undefined,
    storagePath: row.storage_path,
    status: row.status,
    verifiedAt: row.verified_at ?? undefined,
    verifiedBy: row.verified_by,
    createdAt: row.created_at,
  };
}

function normalizeTimelineCategory(
  raw: string
): RetailerTimelineEvent["category"] {
  const upper = raw.toUpperCase();
  if (
    upper === "ONBOARDING" ||
    upper === "VERIFICATION" ||
    upper === "ORDER" ||
    upper === "PAYMENT" ||
    upper === "SECURITY" ||
    upper === "DELIVERY"
  ) {
    return upper;
  }
  return "VERIFICATION";
}

function mapTimelineRow(row: RetailerTimelineEventRow): RetailerTimelineEvent {
  return {
    id: row.id,
    timestamp: row.created_at,
    title: row.title,
    description: row.description,
    actor: row.actor_name,
    actorRole: row.actor_role,
    category: normalizeTimelineCategory(row.category),
  };
}

function classifyError(error: {
  code?: string;
  message?: string;
  status?: number;
}): RetailersError {
  const msg = error.message ?? "Unexpected database error.";
  if (
    error.status === 401 ||
    /jwt|session|not authenticated|auth\.uid/i.test(msg)
  ) {
    return new RetailersError(
      "UNAUTHENTICATED",
      "Your administrator session has expired or is not signed in."
    );
  }
  if (
    error.code === "42501" ||
    error.status === 403 ||
    /unauthorized|row-level security|permission denied|insufficient_privilege|only super admin or accounts executive/i.test(
      msg
    )
  ) {
    return new RetailersError(
      "FORBIDDEN",
      "Access denied: Only SUPER_ADMIN or ACCOUNTS_EXECUTIVE can perform this retailer operation."
    );
  }
  if (error.code === "P0002" || /not found/i.test(msg)) {
    return new RetailersError("NOT_FOUND", msg);
  }
  if (error.code === "23505") {
    return new RetailersError(
      "CONFLICT",
      "A retailer record with this phone number or unique identifier already exists."
    );
  }
  if (
    error.code === "23514" ||
    error.code === "P0001" ||
    error.code === "22023"
  ) {
    return new RetailersError("VALIDATION_ERROR", msg);
  }
  if (/fetch|network|failed to fetch|timeout/i.test(msg)) {
    return new RetailersError(
      "NETWORK_ERROR",
      "Network error while communicating with Supabase. Please retry."
    );
  }
  return new RetailersError("DATABASE_ERROR", msg);
}

export class SupabaseRetailersRepository implements LiveRetailersRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  private async ensureAuthenticated(): Promise<void> {
    const { data, error } = await this.supabase.auth.getUser();
    if (error || !data.user) {
      throw new RetailersError(
        "UNAUTHENTICATED",
        "Sign in with an active administrator account to access retailer records."
      );
    }
  }

  async getAllRetailers(): Promise<LiveRetailerRecord[]> {
    try {
      await this.ensureAuthenticated();

      const [retailersRes, summaryRes] = await Promise.all([
        this.supabase
          .from("retailers")
          .select("*")
          .order("registered_at", { ascending: false })
          .returns<RetailerRow[]>(),
        this.supabase
          .from("v_retailer_360_summary")
          .select("*")
          .returns<Retailer360SummaryRow[]>(),
      ]);

      if (retailersRes.error) throw classifyError(retailersRes.error);
      if (summaryRes.error) throw classifyError(summaryRes.error);

      const summaryMap = new Map<string, Retailer360SummaryRow>();
      for (const s of summaryRes.data ?? []) {
        summaryMap.set(s.retailer_id, s);
      }

      return (retailersRes.data ?? []).map((row) =>
        mapSummaryAndRow(row, summaryMap.get(row.id))
      );
    } catch (err) {
      if (err instanceof RetailersError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async getRetailerById(id: string): Promise<LiveRetailerDetail | null> {
    try {
      await this.ensureAuthenticated();

      const retailerRes = await this.supabase
        .from("retailers")
        .select("*")
        .eq("id", id)
        .maybeSingle<RetailerRow>();

      if (retailerRes.error) throw classifyError(retailerRes.error);
      if (!retailerRes.data) return null;

      const [summaryRes, addressesRes, documentsRes, timelineRes] =
        await Promise.all([
          this.supabase
            .from("v_retailer_360_summary")
            .select("*")
            .eq("retailer_id", id)
            .maybeSingle<Retailer360SummaryRow>(),
          this.supabase
            .from("retailer_addresses")
            .select("*")
            .eq("retailer_id", id)
            .order("is_default", { ascending: false })
            .returns<RetailerAddressRow[]>(),
          this.supabase
            .from("retailer_documents")
            .select("*")
            .eq("retailer_id", id)
            .order("created_at", { ascending: false })
            .returns<RetailerDocumentRow[]>(),
          this.supabase
            .from("retailer_timeline_events")
            .select("*")
            .eq("retailer_id", id)
            .order("created_at", { ascending: false })
            .returns<RetailerTimelineEventRow[]>(),
        ]);

      if (summaryRes.error) throw classifyError(summaryRes.error);
      if (addressesRes.error) throw classifyError(addressesRes.error);
      if (documentsRes.error) throw classifyError(documentsRes.error);
      if (timelineRes.error) throw classifyError(timelineRes.error);

      const base = mapSummaryAndRow(
        retailerRes.data,
        summaryRes.data ?? undefined
      );

      return {
        ...base,
        addresses: (addressesRes.data ?? []).map(mapAddressRow),
        documents: (documentsRes.data ?? []).map(mapDocumentRow),
        timeline: (timelineRes.data ?? []).map(mapTimelineRow),
      };
    } catch (err) {
      if (err instanceof RetailersError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  private getPaginationRange(page: number, pageSize: number) {
    const safePage = Math.max(1, Math.floor(page));
    const safePageSize = Math.min(50, Math.max(1, Math.floor(pageSize)));
    const from = (safePage - 1) * safePageSize;
    const to = from + safePageSize - 1;
    return { safePage, safePageSize, from, to };
  }

  private extractOrderCode(
    joined: { order_code?: string } | Array<{ order_code?: string }> | null | undefined
  ): string | null {
    if (!joined) return null;
    if (Array.isArray(joined)) return joined[0]?.order_code ?? null;
    return joined.order_code ?? null;
  }

  async getRetailerOrders(
    retailerId: string,
    page = 1,
    pageSize = 10
  ): Promise<RetailerScopedPage<LiveRetailerOrderSummary>> {
    try {
      await this.ensureAuthenticated();
      const { safePage, safePageSize, from, to } = this.getPaginationRange(page, pageSize);

      const { data, count, error } = await this.supabase
        .from("orders")
        .select(
          "id, order_code, order_status, payment_status, delivery_status, payment_method, total_payable, amount_paid, scheduled_slot, placed_at, delivered_at, order_items(id, product_name_snapshot, pack_size_snapshot, quantity, crate_count)",
          { count: "exact" }
        )
        .eq("retailer_id", retailerId)
        .order("placed_at", { ascending: false })
        .range(from, to);

      if (error) throw classifyError(error);

      const items: LiveRetailerOrderSummary[] = (data ?? []).map((row: Record<string, unknown>) => ({
        id: String(row.id),
        orderCode: String(row.order_code),
        orderStatus: String(row.order_status),
        paymentStatus: String(row.payment_status),
        deliveryStatus: String(row.delivery_status),
        paymentMethod: String(row.payment_method),
        totalPayable: formatMoneyString(row.total_payable as string | number),
        amountPaid: formatMoneyString(row.amount_paid as string | number),
        scheduledSlot: String(row.scheduled_slot ?? ""),
        placedAt: String(row.placed_at),
        deliveredAt: row.delivered_at ? String(row.delivered_at) : null,
        items: Array.isArray(row.order_items)
          ? row.order_items.map((item: Record<string, unknown>) => ({
              id: String(item.id),
              productName: String(item.product_name_snapshot),
              packSize: String(item.pack_size_snapshot),
              quantity: Number(item.quantity ?? 0),
              crateCount: Number(item.crate_count ?? 0),
            }))
          : [],
      }));

      return {
        items,
        totalCount: count ?? items.length,
        page: safePage,
        pageSize: safePageSize,
      };
    } catch (err) {
      if (err instanceof RetailersError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async getRetailerPayments(
    retailerId: string,
    page = 1,
    pageSize = 10
  ): Promise<RetailerScopedPage<LiveRetailerPaymentSummary>> {
    try {
      await this.ensureAuthenticated();
      const { safePage, safePageSize, from, to } = this.getPaginationRange(page, pageSize);

      const { data, count, error } = await this.supabase
        .from("payments")
        .select(
          "id, payment_code, order_id, amount, amount_received, payment_method, payment_status, receipt_number, provider_payment_id, recorded_by_admin_name, notes, verified_at, created_at, orders(order_code)",
          { count: "exact" }
        )
        .eq("retailer_id", retailerId)
        .order("created_at", { ascending: false })
        .range(from, to);

      if (error) throw classifyError(error);

      const items: LiveRetailerPaymentSummary[] = (data ?? []).map((row: Record<string, unknown>) => ({
        id: String(row.id),
        paymentCode: String(row.payment_code),
        orderId: String(row.order_id),
        orderCode: this.extractOrderCode(
          row.orders as { order_code?: string } | Array<{ order_code?: string }> | null
        ),
        amount: formatMoneyString(row.amount as string | number),
        amountReceived: formatMoneyString(row.amount_received as string | number),
        paymentMethod: String(row.payment_method),
        paymentStatus: String(row.payment_status),
        receiptNumber: row.receipt_number ? String(row.receipt_number) : null,
        providerPaymentId: row.provider_payment_id ? String(row.provider_payment_id) : null,
        recordedByAdminName: row.recorded_by_admin_name ? String(row.recorded_by_admin_name) : null,
        notes: row.notes ? String(row.notes) : null,
        verifiedAt: row.verified_at ? String(row.verified_at) : null,
        createdAt: String(row.created_at),
      }));

      return {
        items,
        totalCount: count ?? items.length,
        page: safePage,
        pageSize: safePageSize,
      };
    } catch (err) {
      if (err instanceof RetailersError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async getRetailerInvoices(
    retailerId: string,
    page = 1,
    pageSize = 10
  ): Promise<RetailerScopedPage<LiveRetailerInvoiceSummary>> {
    try {
      await this.ensureAuthenticated();
      const { safePage, safePageSize, from, to } = this.getPaginationRange(page, pageSize);

      const { data, count, error } = await this.supabase
        .from("invoices")
        .select(
          "id, invoice_number, order_id, invoice_date, subtotal, delivery_fee, total_payable, amount_received, balance_due, status, version, created_at, orders(order_code)",
          { count: "exact" }
        )
        .eq("retailer_id", retailerId)
        .order("invoice_date", { ascending: false })
        .order("created_at", { ascending: false })
        .range(from, to);

      if (error) throw classifyError(error);

      const items: LiveRetailerInvoiceSummary[] = (data ?? []).map((row: Record<string, unknown>) => ({
        id: String(row.id),
        invoiceNumber: String(row.invoice_number),
        orderId: String(row.order_id),
        orderCode: this.extractOrderCode(
          row.orders as { order_code?: string } | Array<{ order_code?: string }> | null
        ),
        invoiceDate: String(row.invoice_date),
        subtotal: formatMoneyString(row.subtotal as string | number),
        deliveryFee: formatMoneyString(row.delivery_fee as string | number),
        totalPayable: formatMoneyString(row.total_payable as string | number),
        amountReceived: formatMoneyString(row.amount_received as string | number),
        balanceDue: formatMoneyString(row.balance_due as string | number),
        status: String(row.status),
        version: String(row.version ?? "v1 (Original)"),
        createdAt: String(row.created_at),
      }));

      return {
        items,
        totalCount: count ?? items.length,
        page: safePage,
        pageSize: safePageSize,
      };
    } catch (err) {
      if (err instanceof RetailersError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async getRetailerDeliveries(
    retailerId: string,
    page = 1,
    pageSize = 10
  ): Promise<RetailerScopedPage<LiveRetailerDeliverySummary>> {
    try {
      await this.ensureAuthenticated();
      const { safePage, safePageSize, from, to } = this.getPaginationRange(page, pageSize);

      const { data, count, error } = await this.supabase
        .from("deliveries")
        .select(
          "id, delivery_code, order_id, driver_name, driver_phone, common_van_info, delivery_status, scheduled_slot, dispatched_at, delivered_at, failure_reason, dispatch_notes, created_at, orders(order_code)",
          { count: "exact" }
        )
        .eq("retailer_id", retailerId)
        .order("created_at", { ascending: false })
        .range(from, to);

      if (error) throw classifyError(error);

      const items: LiveRetailerDeliverySummary[] = (data ?? []).map((row: Record<string, unknown>) => ({
        id: String(row.id),
        deliveryCode: String(row.delivery_code),
        orderId: String(row.order_id),
        orderCode: this.extractOrderCode(
          row.orders as { order_code?: string } | Array<{ order_code?: string }> | null
        ),
        driverName: row.driver_name ? String(row.driver_name) : null,
        driverPhone: row.driver_phone ? String(row.driver_phone) : null,
        commonVanInfo: String(row.common_van_info ?? "Yog Milk Delivery Van"),
        deliveryStatus: String(row.delivery_status),
        scheduledSlot: String(row.scheduled_slot ?? ""),
        dispatchedAt: row.dispatched_at ? String(row.dispatched_at) : null,
        deliveredAt: row.delivered_at ? String(row.delivered_at) : null,
        failureReason: row.failure_reason ? String(row.failure_reason) : null,
        dispatchNotes: row.dispatch_notes ? String(row.dispatch_notes) : null,
        createdAt: String(row.created_at),
      }));

      return {
        items,
        totalCount: count ?? items.length,
        page: safePage,
        pageSize: safePageSize,
      };
    } catch (err) {
      if (err instanceof RetailersError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async updateRetailerStatus(
    retailerId: string,
    status: RetailerApprovalStatus,
    reason?: string
  ): Promise<LiveRetailerDetail> {
    try {
      await this.ensureAuthenticated();

      const { error } = await this.supabase.rpc(
        "admin_update_retailer_status",
        {
          p_retailer_id: retailerId,
          p_status: status,
          p_reason: reason ?? null,
        }
      );

      if (error) throw classifyError(error);

      const updated = await this.getRetailerById(retailerId);
      if (!updated) {
        throw new RetailersError("NOT_FOUND", "Retailer record not found.");
      }
      return updated;
    } catch (err) {
      if (err instanceof RetailersError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async verifyRetailerDocument(
    documentId: string,
    status: "VERIFIED" | "REJECTED",
    notes?: string
  ): Promise<VerifyRetailerDocumentResult> {
    try {
      await this.ensureAuthenticated();

      const { data, error } = await this.supabase.rpc(
        "admin_verify_retailer_document",
        {
          p_document_id: documentId,
          p_status: status,
          p_notes: notes ?? null,
        }
      );

      if (error) throw classifyError(error);

      const payload = (data ?? {}) as {
        success?: boolean;
        document_id?: string;
        status?: "VERIFIED" | "REJECTED";
      };

      return {
        success: payload.success === true,
        documentId: payload.document_id ?? documentId,
        status: payload.status ?? status,
      };
    } catch (err) {
      if (err instanceof RetailersError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async updateRetailerInfo(
    retailerId: string,
    updates: RetailerInfoUpdateInput
  ): Promise<LiveRetailerDetail> {
    try {
      await this.ensureAuthenticated();

      const hasUpdates = Object.values(updates).some((v) => v !== undefined);
      if (!hasUpdates) {
        const current = await this.getRetailerById(retailerId);
        if (!current) {
          throw new RetailersError("NOT_FOUND", "Retailer record not found.");
        }
        return current;
      }

      const { error } = await this.supabase.rpc(
        "admin_update_retailer_profile",
        {
          p_retailer_id: retailerId,
          p_business_name: updates.businessName ?? null,
          p_owner_name: updates.ownerName ?? null,
          p_phone: updates.phone ?? null,
          p_email: updates.email ?? null,
          p_email_set: updates.email !== undefined,
          p_business_type: updates.businessType ?? null,
          p_fssai_number: updates.fssaiNumber ?? null,
          p_fssai_set: updates.fssaiNumber !== undefined,
          p_shop_address: updates.shopAddress ?? null,
          p_city: updates.city ?? null,
          p_district: updates.district ?? null,
          p_district_set: updates.district !== undefined,
          p_state: updates.state ?? null,
          p_pincode: updates.pincode ?? null,
          p_area: updates.area ?? null,
          p_delivery_address: updates.deliveryAddress ?? null,
          p_booth_number: updates.boothNumber ?? null,
          p_booth_set: updates.boothNumber !== undefined,
          p_delivery_slot: updates.deliverySlot ?? null,
          p_daily_milk_demand_liters: updates.dailyMilkDemandLiters ?? null,
        }
      );

      if (error) throw classifyError(error);

      const updated = await this.getRetailerById(retailerId);
      if (!updated) {
        throw new RetailersError("NOT_FOUND", "Retailer record not found.");
      }
      return updated;
    } catch (err) {
      if (err instanceof RetailersError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async getDocumentSignedUrl(
    storagePath: string,
    expiresInSeconds = 300
  ): Promise<string> {
    try {
      await this.ensureAuthenticated();

      const cleanPath = storagePath.trim();
      if (!cleanPath || cleanPath.includes("..")) {
        throw new RetailersError(
          "VALIDATION_ERROR",
          "Invalid document storage path."
        );
      }

      const { data, error } = await this.supabase.storage
        .from("retailer-documents")
        .createSignedUrl(cleanPath, expiresInSeconds);

      if (error) throw classifyError(error);
      if (!data?.signedUrl) {
        throw new RetailersError(
          "NOT_FOUND",
          "Unable to generate signed URL for retailer document."
        );
      }

      return data.signedUrl;
    } catch (err) {
      if (err instanceof RetailersError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }
}
