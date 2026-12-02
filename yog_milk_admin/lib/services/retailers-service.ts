import { z } from "zod";
import {
  LiveRetailerDeliverySummary,
  LiveRetailerDetail,
  LiveRetailerInvoiceSummary,
  LiveRetailerOrderSummary,
  LiveRetailerPaymentSummary,
  LiveRetailerRecord,
  LiveRetailersRepository,
  RetailerApprovalStatus,
  RetailerInfoUpdateInput,
  RetailerScopedPage,
  VerifyRetailerDocumentResult,
} from "@/lib/contracts/retailer";
import { RetailersError } from "@/lib/repositories/retailers-repository";

const uuidSchema = z.string().uuid("Invalid identifier format.");

const retailerStatusSchema = z.enum([
  "WAITING_APPROVAL",
  "APPROVED",
  "SUSPENDED",
  "BLOCKED",
  "REJECTED",
  "DEACTIVATED",
]);

const STATUSES_REQUIRING_REASON: ReadonlySet<RetailerApprovalStatus> =
  new Set<RetailerApprovalStatus>([
    "SUSPENDED",
    "BLOCKED",
    "REJECTED",
    "DEACTIVATED",
  ]);

const PRIVILEGED_KEYS = [
  "id",
  "userId",
  "user_id",
  "approvalStatus",
  "approval_status",
  "accountCode",
  "account_code",
  "holdReason",
  "hold_reason",
  "verifiedAt",
  "verified_at",
  "verifiedBy",
  "verified_by",
  "hasPendingPaymentBlock",
  "has_pending_payment_block",
  "registeredAt",
  "registered_at",
  "createdAt",
  "created_at",
  "updatedAt",
  "updated_at",
] as const;

export const retailerInfoUpdateSchema = z
  .object({
    businessName: z
      .string()
      .trim()
      .min(2, "Business name must be at least 2 characters."),
    ownerName: z
      .string()
      .trim()
      .min(2, "Owner name must be at least 2 characters."),
    phone: z
      .string()
      .trim()
      .regex(
        /^\+?[0-9\s-]{8,18}$/,
        "Enter a valid phone number (8–18 digits)."
      ),
    email: z
      .union([
        z.string().trim().email("Enter a valid email address."),
        z.literal(""),
        z.null(),
      ])
      .transform((val) => (val === "" ? null : val)),
    businessType: z.string().trim().min(2, "Business type is required."),
    fssaiNumber: z
      .union([z.string().trim(), z.null()])
      .transform((val) => (val === "" ? null : val)),
    shopAddress: z
      .string()
      .trim()
      .min(3, "Shop address must be at least 3 characters."),
    city: z.string().trim().min(2, "City is required."),
    district: z
      .union([z.string().trim(), z.null()])
      .transform((val) => (val === "" ? null : val)),
    state: z.string().trim().min(2, "State is required."),
    pincode: z
      .string()
      .trim()
      .regex(/^\d{6}$/, "Pincode must be a 6-digit number."),
    area: z.string().trim().min(2, "Area is required."),
    deliveryAddress: z
      .string()
      .trim()
      .min(3, "Delivery address must be at least 3 characters."),
    boothNumber: z
      .union([z.string().trim(), z.null()])
      .transform((val) => (val === "" ? null : val)),
    deliverySlot: z.string().trim().min(2, "Delivery slot is required."),
    dailyMilkDemandLiters: z
      .number()
      .min(0, "Daily milk demand cannot be negative."),
  })
  .partial()
  .strict();

export class RetailersService {
  constructor(private readonly repository: LiveRetailersRepository) {}

  async listRetailers(): Promise<LiveRetailerRecord[]> {
    return this.repository.getAllRetailers();
  }

  async getRetailerDetail(id: string): Promise<LiveRetailerDetail | null> {
    const parsedId = uuidSchema.safeParse(id);
    if (!parsedId.success) {
      throw new RetailersError(
        "VALIDATION_ERROR",
        parsedId.error.issues[0]?.message ?? "Invalid retailer ID."
      );
    }
    return this.repository.getRetailerById(parsedId.data);
  }

  async listRetailerOrders(
    retailerId: string,
    page = 1,
    pageSize = 10
  ): Promise<RetailerScopedPage<LiveRetailerOrderSummary>> {
    const parsedId = uuidSchema.safeParse(retailerId);
    if (!parsedId.success) {
      throw new RetailersError("VALIDATION_ERROR", "Invalid retailer ID.");
    }
    return this.repository.getRetailerOrders(parsedId.data, page, pageSize);
  }

  async listRetailerPayments(
    retailerId: string,
    page = 1,
    pageSize = 10
  ): Promise<RetailerScopedPage<LiveRetailerPaymentSummary>> {
    const parsedId = uuidSchema.safeParse(retailerId);
    if (!parsedId.success) {
      throw new RetailersError("VALIDATION_ERROR", "Invalid retailer ID.");
    }
    return this.repository.getRetailerPayments(parsedId.data, page, pageSize);
  }

  async listRetailerInvoices(
    retailerId: string,
    page = 1,
    pageSize = 10
  ): Promise<RetailerScopedPage<LiveRetailerInvoiceSummary>> {
    const parsedId = uuidSchema.safeParse(retailerId);
    if (!parsedId.success) {
      throw new RetailersError("VALIDATION_ERROR", "Invalid retailer ID.");
    }
    return this.repository.getRetailerInvoices(parsedId.data, page, pageSize);
  }

  async listRetailerDeliveries(
    retailerId: string,
    page = 1,
    pageSize = 10
  ): Promise<RetailerScopedPage<LiveRetailerDeliverySummary>> {
    const parsedId = uuidSchema.safeParse(retailerId);
    if (!parsedId.success) {
      throw new RetailersError("VALIDATION_ERROR", "Invalid retailer ID.");
    }
    return this.repository.getRetailerDeliveries(parsedId.data, page, pageSize);
  }

  async updateStatus(
    retailerId: string,
    status: RetailerApprovalStatus,
    reason?: string
  ): Promise<LiveRetailerDetail> {
    const idCheck = uuidSchema.safeParse(retailerId);
    if (!idCheck.success) {
      throw new RetailersError("VALIDATION_ERROR", "Invalid retailer ID.");
    }

    const statusCheck = retailerStatusSchema.safeParse(status);
    if (!statusCheck.success) {
      throw new RetailersError(
        "VALIDATION_ERROR",
        "Unsupported retailer status."
      );
    }

    const trimmedReason = reason?.trim();
    if (STATUSES_REQUIRING_REASON.has(statusCheck.data) && !trimmedReason) {
      throw new RetailersError(
        "VALIDATION_ERROR",
        `A reason is required when setting retailer status to ${statusCheck.data}.`
      );
    }

    return this.repository.updateRetailerStatus(
      idCheck.data,
      statusCheck.data,
      trimmedReason || undefined
    );
  }

  async verifyDocument(
    documentId: string,
    status: "VERIFIED" | "REJECTED",
    notes?: string
  ): Promise<VerifyRetailerDocumentResult> {
    const idCheck = uuidSchema.safeParse(documentId);
    if (!idCheck.success) {
      throw new RetailersError("VALIDATION_ERROR", "Invalid document ID.");
    }

    if (status !== "VERIFIED" && status !== "REJECTED") {
      throw new RetailersError(
        "VALIDATION_ERROR",
        "Document status must be VERIFIED or REJECTED."
      );
    }

    const trimmedNotes = notes?.trim();
    if (status === "REJECTED" && !trimmedNotes) {
      throw new RetailersError(
        "VALIDATION_ERROR",
        "A rejection note is required when rejecting a document."
      );
    }

    return this.repository.verifyRetailerDocument(
      idCheck.data,
      status,
      trimmedNotes || undefined
    );
  }

  async updateInfo(
    retailerId: string,
    updates: RetailerInfoUpdateInput
  ): Promise<LiveRetailerDetail> {
    const idCheck = uuidSchema.safeParse(retailerId);
    if (!idCheck.success) {
      throw new RetailersError("VALIDATION_ERROR", "Invalid retailer ID.");
    }

    for (const key of PRIVILEGED_KEYS) {
      if (key in (updates as Record<string, unknown>)) {
        throw new RetailersError(
          "FORBIDDEN",
          `Privileged column "${key}" cannot be modified via retailer info update.`
        );
      }
    }

    const parsed = retailerInfoUpdateSchema.safeParse(updates);
    if (!parsed.success) {
      throw new RetailersError(
        "VALIDATION_ERROR",
        parsed.error.issues[0]?.message ?? "Invalid retailer update input."
      );
    }

    return this.repository.updateRetailerInfo(idCheck.data, parsed.data);
  }

  async getDocumentUrl(storagePath: string): Promise<string> {
    const clean = storagePath.trim();
    if (!clean || clean.includes("..")) {
      throw new RetailersError(
        "VALIDATION_ERROR",
        "Invalid document storage path."
      );
    }
    return this.repository.getDocumentSignedUrl(clean);
  }
}
