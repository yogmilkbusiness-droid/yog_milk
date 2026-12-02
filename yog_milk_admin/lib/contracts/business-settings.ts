export const PENDING_CONFIGURATION_MARKER = "PENDING_CONFIGURATION";

/**
 * Exact PostgreSQL row shape for `public.business_settings`.
 * Monetary columns are represented as strings or numbers from PostgREST NUMERIC(10,2).
 */
export interface BusinessSettingsRow {
  id: number;
  firm_name: string;
  legal_entity_name: string;
  fssai_license_number: string;
  central_hub_address: string;
  operational_phone: string;
  escalation_email: string;
  invoice_subtitle: string;
  invoice_return_memo: string;
  default_delivery_slot: string;
  dawn_cutoff_buffer_minutes: number;
  delivery_fee: string | number;
  free_delivery_threshold: string | number;
  cod_max_order_amount: string | number | null;
  strict_non_gst_compliance: boolean;
  updated_by: string | null;
  updated_at: string;
}

/**
 * Domain model consumed by the Admin Settings UI and services.
 * Monetary fields are normalized to 2-decimal strings (e.g. "50.00") to avoid
 * IEEE-754 floating-point precision errors.
 */
export interface BusinessSettingsData {
  id: number;
  firmName: string;
  legalEntityName: string;
  fssaiLicenseNumber: string;
  centralHubAddress: string;
  operationalPhone: string;
  escalationEmail: string;
  invoiceSubtitle: string;
  invoiceReturnMemo: string;
  defaultDeliverySlot: string;
  dawnCutoffBufferMinutes: number;
  deliveryFee: string;
  freeDeliveryThreshold: string;
  codMaxOrderAmount: string | null;
  strictNonGstCompliance: boolean;
  updatedBy: string | null;
  updatedAt: string;
}

export type BusinessSettingsUpdateInput = Partial<
  Omit<BusinessSettingsData, "id" | "strictNonGstCompliance" | "updatedBy" | "updatedAt">
>;

export interface BusinessSettingsRepository {
  getBusinessSettings(): Promise<BusinessSettingsData>;
  updateBusinessSettings(
    updates: BusinessSettingsUpdateInput
  ): Promise<BusinessSettingsData>;
}
