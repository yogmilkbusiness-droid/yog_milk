import { z } from "zod";
import {
  BusinessSettingsData,
  BusinessSettingsRepository,
  BusinessSettingsUpdateInput,
  PENDING_CONFIGURATION_MARKER,
} from "@/lib/contracts/business-settings";
import {
  BusinessSettingsError,
  formatDecimalString,
} from "@/lib/repositories/business-settings-repository";

const decimalAmountSchema = z
  .string()
  .trim()
  .regex(/^\d+(?:\.\d{1,2})?$/, "Enter a valid non-negative amount (up to 2 decimal places).");

const emailOrPendingSchema = z
  .string()
  .trim()
  .refine(
    (val) =>
      val === PENDING_CONFIGURATION_MARKER ||
      z.string().email().safeParse(val).success,
    `Enter a valid email address or keep "${PENDING_CONFIGURATION_MARKER}".`
  );

const phoneOrPendingSchema = z
  .string()
  .trim()
  .refine(
    (val) =>
      val === PENDING_CONFIGURATION_MARKER ||
      /^\+?[0-9\s-]{8,18}$/.test(val),
    `Enter a valid phone number (8–18 digits) or keep "${PENDING_CONFIGURATION_MARKER}".`
  );

export const businessSettingsUpdateSchema = z.object({
  firmName: z.string().trim().min(2, "Firm name must be at least 2 characters."),
  legalEntityName: z
    .string()
    .trim()
    .min(2, "Legal entity name must be at least 2 characters."),
  fssaiLicenseNumber: z
    .string()
    .trim()
    .min(3, "FSSAI license number is required."),
  centralHubAddress: z
    .string()
    .trim()
    .min(5, "Central hub address must be at least 5 characters."),
  operationalPhone: phoneOrPendingSchema,
  escalationEmail: emailOrPendingSchema,
  invoiceSubtitle: z
    .string()
    .trim()
    .min(2, "Invoice subtitle is required."),
  invoiceReturnMemo: z
    .string()
    .trim()
    .min(2, "Invoice return memo is required."),
  defaultDeliverySlot: z
    .string()
    .trim()
    .min(2, "Default delivery slot is required."),
  dawnCutoffBufferMinutes: z
    .number()
    .int("Cutoff buffer must be a whole number of minutes.")
    .min(0, "Cutoff buffer cannot be negative."),
  deliveryFee: decimalAmountSchema,
  freeDeliveryThreshold: decimalAmountSchema,
  codMaxOrderAmount: z
    .union([decimalAmountSchema, z.null()])
    .refine(
      (val) => val === null || Number(val) > 0,
      "COD maximum order amount must be greater than 0 when specified."
    ),
});

export class BusinessSettingsService {
  constructor(private readonly repository: BusinessSettingsRepository) {}

  async load(): Promise<BusinessSettingsData> {
    return this.repository.getBusinessSettings();
  }

  async save(
    input: BusinessSettingsUpdateInput
  ): Promise<BusinessSettingsData> {
    const parsed = businessSettingsUpdateSchema.partial().safeParse(input);
    if (!parsed.success) {
      const firstIssue = parsed.error.issues[0];
      throw new BusinessSettingsError(
        "VALIDATION_ERROR",
        firstIssue?.message ?? "Invalid business settings input."
      );
    }

    const normalized: BusinessSettingsUpdateInput = { ...parsed.data };
    if (normalized.deliveryFee !== undefined) {
      normalized.deliveryFee = formatDecimalString(normalized.deliveryFee);
    }
    if (normalized.freeDeliveryThreshold !== undefined) {
      normalized.freeDeliveryThreshold = formatDecimalString(
        normalized.freeDeliveryThreshold
      );
    }
    if (
      normalized.codMaxOrderAmount !== undefined &&
      normalized.codMaxOrderAmount !== null
    ) {
      normalized.codMaxOrderAmount = formatDecimalString(
        normalized.codMaxOrderAmount
      );
    }

    return this.repository.updateBusinessSettings(normalized);
  }
}

export function getPendingConfigurationFields(
  settings: BusinessSettingsData
): string[] {
  const pending: string[] = [];
  if (settings.fssaiLicenseNumber === PENDING_CONFIGURATION_MARKER)
    pending.push("FSSAI License Number");
  if (settings.centralHubAddress === PENDING_CONFIGURATION_MARKER)
    pending.push("Central Hub Address");
  if (settings.operationalPhone === PENDING_CONFIGURATION_MARKER)
    pending.push("Operational Phone");
  if (settings.escalationEmail === PENDING_CONFIGURATION_MARKER)
    pending.push("Escalation Email");
  return pending;
}
