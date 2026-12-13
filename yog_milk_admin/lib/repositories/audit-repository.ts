import { SupabaseClient } from "@supabase/supabase-js";
import { AuditActionType, AuditLogEntry } from "@/lib/contracts/audit";

export interface AuditChainVerification {
  isValid: boolean;
  totalRows: number;
  brokenAtSeq: number | null;
}

function mapActionType(raw: string): AuditActionType {
  const up = raw.toUpperCase();
  if (up.includes("CANCEL")) return "ORDER_CANCELLED";
  if (up.includes("ORDER")) return "ORDER_CONFIRMED";
  if (up.includes("PAYMENT") || up.includes("REFUND") || up.includes("INVOICE")) {
    return "PAYMENT_RECORDED";
  }
  if (up.includes("SUSPEND")) return "RETAILER_SUSPENDED";
  if (up.includes("RETAILER")) return "RETAILER_APPROVED";
  if (up.includes("SCHEDULE")) return "SCHEDULE_UPDATED";
  if (up.includes("DELIVERY")) return "DELIVERY_STATUS_CHANGED";
  if (up.includes("BROADCAST")) return "BROADCAST_SENT";
  if (up.includes("SETTING")) return "SETTINGS_UPDATED";
  return "PRICE_UPDATED";
}

function mapEntityType(
  raw: string
): AuditLogEntry["affectedRecord"]["type"] {
  const up = raw.toUpperCase();
  if (up.includes("PAYMENT")) return "PAYMENT";
  if (up.includes("INVOICE")) return "INVOICE";
  if (up.includes("RETAILER")) return "RETAILER";
  if (up.includes("PRODUCT") || up.includes("CATEGORY")) return "PRODUCT";
  if (up.includes("DELIVERY")) return "DELIVERY";
  if (up.includes("SCHEDULE")) return "SCHEDULE";
  if (up.includes("SETTING")) return "SETTINGS";
  return "ORDER";
}

export class SupabaseAuditRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  async getLogs(): Promise<AuditLogEntry[]> {
    const { data, error } = await this.supabase
      .from("audit_logs")
      .select(
        "id, seq_num, actor_user_id, actor_name, actor_role, action_type, action_label, target_entity_type, target_entity_id, before_state, after_state, reason, ip_address, tamper_seal_hash, created_at"
      )
      .order("seq_num", { ascending: false })
      .limit(200);

    if (error) throw new Error(error.message);

    return (data ?? []).map((row) => {
      const r = row as Record<string, unknown>;
      return {
        id: String(r.id),
        actor: {
          id: String(r.actor_user_id ?? ""),
          name: String(r.actor_name ?? "Admin"),
          role: String(r.actor_role ?? "ADMIN"),
          email: "",
        },
        action: mapActionType(String(r.action_type ?? "")),
        actionLabel: String(r.action_label ?? r.action_type ?? "Audit Event"),
        affectedRecord: {
          type: mapEntityType(String(r.target_entity_type ?? "ORDER")),
          id: String(r.target_entity_id ?? ""),
        },
        previousValue: r.before_state ? JSON.stringify(r.before_state) : null,
        newValue: r.after_state ? JSON.stringify(r.after_state) : "{}",
        timestamp: String(r.created_at),
        reason: (r.reason as string | null) ?? undefined,
        ipAddress: (r.ip_address as string | null) ?? undefined,
        tamperSealHash: String(r.tamper_seal_hash ?? ""),
      };
    });
  }

  async verifyChain(): Promise<AuditChainVerification> {
    const { data, error } = await this.supabase.rpc("verify_audit_log_chain");
    if (error || !data) {
      return { isValid: false, totalRows: 0, brokenAtSeq: null };
    }
    const row = Array.isArray(data) ? data[0] : data;
    const obj = (row ?? {}) as Record<string, unknown>;
    const brokenSeq = obj.broken_seq_num ?? obj.broken_at_seq;
    return {
      isValid: Boolean(obj.is_valid ?? obj.valid ?? false),
      totalRows: Number(obj.total_rows ?? obj.checked_count ?? 0),
      brokenAtSeq: brokenSeq != null ? Number(brokenSeq) : null,
    };
  }
}
