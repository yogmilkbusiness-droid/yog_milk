import { SupabaseClient } from "@supabase/supabase-js";
import {
  BusinessSettingsData,
  BusinessSettingsRepository,
  BusinessSettingsRow,
  BusinessSettingsUpdateInput,
} from "@/lib/contracts/business-settings";

export type BusinessSettingsErrorCode =
  | "UNAUTHENTICATED"
  | "FORBIDDEN"
  | "NOT_FOUND"
  | "VALIDATION_ERROR"
  | "NETWORK_ERROR"
  | "DATABASE_ERROR";

export class BusinessSettingsError extends Error {
  public readonly code: BusinessSettingsErrorCode;

  constructor(code: BusinessSettingsErrorCode, message: string) {
    super(message);
    this.name = "BusinessSettingsError";
    this.code = code;
  }
}

/**
 * Formats a PostgREST NUMERIC(10,2) value as an exact 2-decimal string without
 * floating-point arithmetic errors.
 */
export function formatDecimalString(value: string | number): string {
  const raw = typeof value === "number" ? value.toFixed(2) : value.trim();
  const match = raw.match(/^(-?\d+)(?:\.(\d+))?$/);
  if (!match) {
    throw new BusinessSettingsError(
      "VALIDATION_ERROR",
      `Invalid decimal value: "${value}".`
    );
  }
  const intPart = match[1];
  const fracPart = (match[2] ?? "").padEnd(2, "0").slice(0, 2);
  return `${intPart}.${fracPart}`;
}

export function mapRowToBusinessSettings(
  row: BusinessSettingsRow
): BusinessSettingsData {
  return {
    id: row.id,
    firmName: row.firm_name,
    legalEntityName: row.legal_entity_name,
    fssaiLicenseNumber: row.fssai_license_number,
    centralHubAddress: row.central_hub_address,
    operationalPhone: row.operational_phone,
    escalationEmail: row.escalation_email,
    invoiceSubtitle: row.invoice_subtitle,
    invoiceReturnMemo: row.invoice_return_memo,
    defaultDeliverySlot: row.default_delivery_slot,
    dawnCutoffBufferMinutes: row.dawn_cutoff_buffer_minutes,
    deliveryFee: formatDecimalString(row.delivery_fee),
    freeDeliveryThreshold: formatDecimalString(row.free_delivery_threshold),
    codMaxOrderAmount:
      row.cod_max_order_amount === null
        ? null
        : formatDecimalString(row.cod_max_order_amount),
    strictNonGstCompliance: row.strict_non_gst_compliance,
    updatedBy: row.updated_by,
    updatedAt: row.updated_at,
  };
}

function mapUpdateInputToRow(
  updates: BusinessSettingsUpdateInput
): Partial<BusinessSettingsRow> {
  const payload: Partial<BusinessSettingsRow> = {};
  if (updates.firmName !== undefined) payload.firm_name = updates.firmName;
  if (updates.legalEntityName !== undefined)
    payload.legal_entity_name = updates.legalEntityName;
  if (updates.fssaiLicenseNumber !== undefined)
    payload.fssai_license_number = updates.fssaiLicenseNumber;
  if (updates.centralHubAddress !== undefined)
    payload.central_hub_address = updates.centralHubAddress;
  if (updates.operationalPhone !== undefined)
    payload.operational_phone = updates.operationalPhone;
  if (updates.escalationEmail !== undefined)
    payload.escalation_email = updates.escalationEmail;
  if (updates.invoiceSubtitle !== undefined)
    payload.invoice_subtitle = updates.invoiceSubtitle;
  if (updates.invoiceReturnMemo !== undefined)
    payload.invoice_return_memo = updates.invoiceReturnMemo;
  if (updates.defaultDeliverySlot !== undefined)
    payload.default_delivery_slot = updates.defaultDeliverySlot;
  if (updates.dawnCutoffBufferMinutes !== undefined)
    payload.dawn_cutoff_buffer_minutes = updates.dawnCutoffBufferMinutes;
  if (updates.deliveryFee !== undefined)
    payload.delivery_fee = formatDecimalString(updates.deliveryFee);
  if (updates.freeDeliveryThreshold !== undefined)
    payload.free_delivery_threshold = formatDecimalString(
      updates.freeDeliveryThreshold
    );
  if (updates.codMaxOrderAmount !== undefined) {
    payload.cod_max_order_amount =
      updates.codMaxOrderAmount === null
        ? null
        : formatDecimalString(updates.codMaxOrderAmount);
  }
  return payload;
}

function classifySupabaseError(error: {
  code?: string;
  message?: string;
  status?: number;
}): BusinessSettingsError {
  const msg = error.message ?? "Unexpected database error.";
  if (
    error.status === 401 ||
    /jwt|session|not authenticated|auth/i.test(msg)
  ) {
    return new BusinessSettingsError(
      "UNAUTHENTICATED",
      "Your administrator session has expired or is not signed in. Please sign in again."
    );
  }
  if (
    error.code === "42501" ||
    error.status === 403 ||
    /row-level security|permission denied|insufficient_privilege/i.test(msg)
  ) {
    return new BusinessSettingsError(
      "FORBIDDEN",
      "Access denied: Only an active SUPER_ADMIN can modify business settings."
    );
  }
  if (error.code === "23514") {
    return new BusinessSettingsError(
      "VALIDATION_ERROR",
      `Database constraint rejected the submitted values: ${msg}`
    );
  }
  if (/fetch|network|failed to fetch|timeout/i.test(msg)) {
    return new BusinessSettingsError(
      "NETWORK_ERROR",
      "Network error while communicating with Supabase. Please check your connection and retry."
    );
  }
  return new BusinessSettingsError("DATABASE_ERROR", msg);
}

export class SupabaseBusinessSettingsRepository
  implements BusinessSettingsRepository
{
  constructor(private readonly supabase: SupabaseClient) {}

  async getBusinessSettings(): Promise<BusinessSettingsData> {
    try {
      const { data: userData, error: userError } =
        await this.supabase.auth.getUser();
      if (userError || !userData.user) {
        throw new BusinessSettingsError(
          "UNAUTHENTICATED",
          "Sign in with an active administrator account to load live business settings."
        );
      }

      const { data, error } = await this.supabase
        .from("business_settings")
        .select("*")
        .eq("id", 1)
        .single<BusinessSettingsRow>();

      if (error) {
        throw classifySupabaseError(error);
      }
      if (!data) {
        throw new BusinessSettingsError(
          "NOT_FOUND",
          "Singleton business_settings record (id = 1) was not found."
        );
      }

      return mapRowToBusinessSettings(data);
    } catch (err) {
      if (err instanceof BusinessSettingsError) throw err;
      throw classifySupabaseError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async updateBusinessSettings(
    updates: BusinessSettingsUpdateInput
  ): Promise<BusinessSettingsData> {
    try {
      const { data: userData, error: userError } =
        await this.supabase.auth.getUser();
      if (userError || !userData.user) {
        throw new BusinessSettingsError(
          "UNAUTHENTICATED",
          "Your session is missing or expired. Please sign in as SUPER_ADMIN to save changes."
        );
      }

      const payload = mapUpdateInputToRow(updates);
      if (Object.keys(payload).length === 0) {
        return this.getBusinessSettings();
      }

      // RLS policy `business_settings_update_super_admin` enforces SUPER_ADMIN
      // on the database side; zero rows returned indicates RLS rejection.
      // Actor attribution (`updated_by`) is derived server-side by PostgreSQL.
      const { data, error } = await this.supabase
        .from("business_settings")
        .update(payload)
        .eq("id", 1)
        .select("*")
        .maybeSingle<BusinessSettingsRow>();

      if (error) {
        throw classifySupabaseError(error);
      }
      if (!data) {
        throw new BusinessSettingsError(
          "FORBIDDEN",
          "Access denied: Only an active SUPER_ADMIN can update business settings."
        );
      }

      return mapRowToBusinessSettings(data);
    } catch (err) {
      if (err instanceof BusinessSettingsError) throw err;
      throw classifySupabaseError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }
}
