export type RetailerApprovalStatus =
  | "APPROVED"
  | "WAITING_APPROVAL"
  | "SUSPENDED"
  | "BLOCKED"
  | "REJECTED"
  | "DEACTIVATED";

export type RetailerDocumentStatus = "PENDING_REVIEW" | "VERIFIED" | "REJECTED";

export type RetailerDocumentType =
  | "FSSAI_LICENSE"
  | "SHOP_ESTABLISHMENT"
  | "IDENTITY_PROOF"
  | "STOREFRONT_PHOTO";

export interface FrequentProduct {
  productId: string;
  name: string;
  packSize: string;
  category: string;
  avgDailyUnits: number;
  highlightTag?: string;
}

export interface RetailerDocument {
  id: string;
  title: string;
  documentType: RetailerDocumentType;
  fileNumber?: string;
  storagePath?: string | null;
  status: RetailerDocumentStatus;
  verifiedAt?: string;
  verifiedBy?: string | null;
  createdAt?: string;
}

export interface RetailerAddress {
  id: string;
  retailerId: string;
  title: string;
  businessName: string;
  street: string;
  area: string;
  city: string;
  pincode: string;
  dropInstructions: string | null;
  contactPerson: string;
  contactPhone: string;
  isDefault: boolean;
  createdAt: string;
  updatedAt: string;
}

export interface RetailerTimelineEvent {
  id: string;
  timestamp: string;
  title: string;
  description: string;
  actor: string;
  actorRole: string;
  category:
    | "ONBOARDING"
    | "VERIFICATION"
    | "ORDER"
    | "PAYMENT"
    | "SECURITY"
    | "DELIVERY";
}

/**
 * Legacy mock UI contract retained for mock-backed pages until Step 2/3 wiring.
 */
export interface Retailer {
  id: string;
  accountCode: string;
  businessName: string;
  ownerName: string;
  phone: string;
  email?: string;
  city: string;
  area: string;
  deliveryAddress: string;
  boothNumber?: string;
  status: RetailerApprovalStatus;
  statusNote?: string;
  hasPendingPaymentBlock: boolean;
  outstandingBalance: number;
  totalOrdersCount: number;
  totalBilledValue: number;
  totalPaymentsReceived: number;
  deliveredOrdersCount: number;
  registeredAt: string;
  verifiedAt?: string;
  verifiedBy?: string;

  // Mock-only route & logistics fields (not present in current PostgreSQL schema)
  assignedRouteId: string;
  assignedRouteName: string;
  deliverySlot: string;
  dailyMilkDemandLiters: number;

  // Business & FSSAI (Rule 4.5 Commercial Non-GST)
  fssaiNumber: string;
  gstExemptNotice: string;

  // Summary Metrics
  lastOrderCode?: string;
  lastOrderDate?: string;
  lastOrderAmount?: number;
  lastPaymentDate?: string;
  lastPaymentAmount?: number;
  lastPaymentMethod?: string;

  // Breakdown Collections
  frequentProducts: FrequentProduct[];
  documents: RetailerDocument[];
  timeline: RetailerTimelineEvent[];
}

export interface RetailerRepository {
  getAllRetailers(): Promise<Retailer[]>;
  getRetailerById(id: string): Promise<Retailer | null>;
  updateRetailerStatus(
    id: string,
    status: RetailerApprovalStatus,
    adminId: string,
    reason?: string
  ): Promise<Retailer>;
  updateRetailerInfo(
    id: string,
    updates: Partial<
      Pick<
        Retailer,
        | "businessName"
        | "ownerName"
        | "phone"
        | "email"
        | "deliveryAddress"
        | "assignedRouteId"
        | "assignedRouteName"
        | "deliverySlot"
      >
    >,
    adminId: string
  ): Promise<Retailer>;
  getPendingVerificationRetailers(): Promise<Retailer[]>;
}

// ============================================================================
// Live Supabase Database Row Contracts (1:1 with PostgreSQL schema)
// ============================================================================

export interface RetailerRow {
  id: string;
  user_id: string | null;
  account_code: string;
  business_name: string;
  owner_name: string;
  phone: string;
  email: string | null;
  business_type: string;
  fssai_number: string | null;
  shop_address: string;
  city: string;
  district: string | null;
  state: string;
  pincode: string;
  area: string;
  delivery_address: string;
  booth_number: string | null;
  approval_status: RetailerApprovalStatus;
  hold_reason: string | null;
  has_pending_payment_block: boolean;
  delivery_slot: string;
  daily_milk_demand_liters: string | number;
  registered_at: string;
  verified_at: string | null;
  verified_by: string | null;
  created_at: string;
  updated_at: string;
}

export interface Retailer360SummaryRow {
  retailer_id: string;
  account_code: string;
  business_name: string;
  approval_status: RetailerApprovalStatus;
  has_pending_payment_block: boolean;
  total_orders_count: number;
  delivered_orders_count: number;
  total_billed_value: string | number;
  total_payments_received: string | number;
  outstanding_balance: string | number;
}

export interface RetailerAddressRow {
  id: string;
  retailer_id: string;
  title: string;
  business_name: string;
  street: string;
  area: string;
  city: string;
  pincode: string;
  drop_instructions: string | null;
  contact_person: string;
  contact_phone: string;
  is_default: boolean;
  created_at: string;
  updated_at: string;
}

export interface RetailerDocumentRow {
  id: string;
  retailer_id: string;
  title: string;
  document_type: RetailerDocumentType;
  file_number: string | null;
  storage_path: string | null;
  status: RetailerDocumentStatus;
  verified_at: string | null;
  verified_by: string | null;
  created_at: string;
}

export interface RetailerTimelineEventRow {
  id: string;
  retailer_id: string;
  title: string;
  description: string;
  actor_id: string | null;
  actor_name: string;
  actor_role: string;
  category: string;
  created_at: string;
}

/**
 * Authoritative live domain model mapped from `public.retailers` and
 * `public.v_retailer_360_summary`.
 */
export interface LiveRetailerRecord {
  id: string;
  userId: string | null;
  accountCode: string;
  businessName: string;
  ownerName: string;
  phone: string;
  email: string | null;
  businessType: string;
  fssaiNumber: string | null;
  shopAddress: string;
  city: string;
  district: string | null;
  state: string;
  pincode: string;
  area: string;
  deliveryAddress: string;
  boothNumber: string | null;
  approvalStatus: RetailerApprovalStatus;
  holdReason: string | null;
  hasPendingPaymentBlock: boolean;
  deliverySlot: string;
  dailyMilkDemandLiters: number;
  registeredAt: string;
  verifiedAt: string | null;
  verifiedBy: string | null;
  createdAt: string;
  updatedAt: string;
  // Summary metrics from v_retailer_360_summary
  totalOrdersCount: number;
  deliveredOrdersCount: number;
  totalBilledValue: string;
  totalPaymentsReceived: string;
  outstandingBalance: string;
}

export interface LiveRetailerDetail extends LiveRetailerRecord {
  addresses: RetailerAddress[];
  documents: RetailerDocument[];
  timeline: RetailerTimelineEvent[];
}

/**
 * Permitted non-privileged columns editable by authorized admins via
 * `UPDATE public.retailers`. Excludes `approval_status`, `account_code`,
 * `hold_reason`, `verified_at`, `verified_by`, `has_pending_payment_block`.
 */
export interface RetailerInfoUpdateInput {
  businessName?: string;
  ownerName?: string;
  phone?: string;
  email?: string | null;
  businessType?: string;
  fssaiNumber?: string | null;
  shopAddress?: string;
  city?: string;
  district?: string | null;
  state?: string;
  pincode?: string;
  area?: string;
  deliveryAddress?: string;
  boothNumber?: string | null;
  deliverySlot?: string;
  dailyMilkDemandLiters?: number;
}

export interface VerifyRetailerDocumentResult {
  success: boolean;
  documentId: string;
  status: "VERIFIED" | "REJECTED";
}

export interface RetailerScopedPage<T> {
  items: T[];
  totalCount: number;
  page: number;
  pageSize: number;
}

export interface LiveRetailerOrderItemSummary {
  id: string;
  productName: string;
  packSize: string;
  quantity: number;
  crateCount: number;
}

export interface LiveRetailerOrderSummary {
  id: string;
  orderCode: string;
  orderStatus: string;
  paymentStatus: string;
  deliveryStatus: string;
  paymentMethod: string;
  totalPayable: string;
  amountPaid: string;
  scheduledSlot: string;
  placedAt: string;
  deliveredAt: string | null;
  items: LiveRetailerOrderItemSummary[];
}

export interface LiveRetailerPaymentSummary {
  id: string;
  paymentCode: string;
  orderId: string;
  orderCode: string | null;
  amount: string;
  amountReceived: string;
  paymentMethod: string;
  paymentStatus: string;
  receiptNumber: string | null;
  providerPaymentId: string | null;
  recordedByAdminName: string | null;
  notes: string | null;
  verifiedAt: string | null;
  createdAt: string;
}

export interface LiveRetailerInvoiceSummary {
  id: string;
  invoiceNumber: string;
  orderId: string;
  orderCode: string | null;
  invoiceDate: string;
  subtotal: string;
  deliveryFee: string;
  totalPayable: string;
  amountReceived: string;
  balanceDue: string;
  status: string;
  version: string;
  createdAt: string;
}

export interface LiveRetailerDeliverySummary {
  id: string;
  deliveryCode: string;
  orderId: string;
  orderCode: string | null;
  driverName: string | null;
  driverPhone: string | null;
  commonVanInfo: string;
  deliveryStatus: string;
  scheduledSlot: string;
  dispatchedAt: string | null;
  deliveredAt: string | null;
  failureReason: string | null;
  dispatchNotes: string | null;
  createdAt: string;
}

export interface LiveRetailersRepository {
  getAllRetailers(): Promise<LiveRetailerRecord[]>;
  getRetailerById(id: string): Promise<LiveRetailerDetail | null>;
  getRetailerOrders(
    retailerId: string,
    page?: number,
    pageSize?: number
  ): Promise<RetailerScopedPage<LiveRetailerOrderSummary>>;
  getRetailerPayments(
    retailerId: string,
    page?: number,
    pageSize?: number
  ): Promise<RetailerScopedPage<LiveRetailerPaymentSummary>>;
  getRetailerInvoices(
    retailerId: string,
    page?: number,
    pageSize?: number
  ): Promise<RetailerScopedPage<LiveRetailerInvoiceSummary>>;
  getRetailerDeliveries(
    retailerId: string,
    page?: number,
    pageSize?: number
  ): Promise<RetailerScopedPage<LiveRetailerDeliverySummary>>;
  updateRetailerStatus(
    retailerId: string,
    status: RetailerApprovalStatus,
    reason?: string
  ): Promise<LiveRetailerDetail>;
  verifyRetailerDocument(
    documentId: string,
    status: "VERIFIED" | "REJECTED",
    notes?: string
  ): Promise<VerifyRetailerDocumentResult>;
  updateRetailerInfo(
    retailerId: string,
    updates: RetailerInfoUpdateInput
  ): Promise<LiveRetailerDetail>;
  getDocumentSignedUrl(
    storagePath: string,
    expiresInSeconds?: number
  ): Promise<string>;
}
