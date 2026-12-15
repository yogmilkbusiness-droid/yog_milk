import { SupabaseClient } from "@supabase/supabase-js";
import { nextRealtimeChannelName } from "@/lib/supabase/realtime";
import {
  AdminNotification,
  AdminNotificationType,
  NotificationCategory,
  NotificationPriority,
} from "@/lib/contracts/notification";

export interface NotificationListQuery {
  category?: NotificationCategory;
  unreadOnly?: boolean;
  search?: string;
}

export interface SendAdminBroadcastParams {
  title: string;
  message: string;
  audience: "ALL_RETAILERS" | "PENDING_PAYMENT_ONLY" | "SPECIFIC_RETAILER";
  targetRetailerUserId?: string;
  priority: NotificationPriority;
}

interface NotificationRow {
  id: string;
  recipient_user_id: string | null;
  recipient_role: "RETAILER" | "ADMIN";
  category: "ORDERS" | "DELIVERIES" | "PAYMENTS" | "SYSTEM" | "BROADCASTS";
  priority: NotificationPriority;
  event_type: string;
  title_en: string;
  body_en: string;
  reference_id: string | null;
  action_route: string | null;
  is_read: boolean;
  created_at: string;
}

function mapEventType(eventType: string, category: string): AdminNotificationType {
  const up = eventType.toUpperCase();
  if (up.includes("ORDER_PLACED")) return "ORDER_NEW";
  if (up.includes("ORDER")) return "ORDER_UPDATE";
  if (up.includes("PAYMENT_FAILED")) return "PAYMENT_FAILED";
  if (up.includes("PAYMENT")) return "PAYMENT_RECEIVED";
  if (up.includes("DELIVERY")) return "DELIVERY_UPDATE";
  if (up.includes("SCHEDULE")) return "SCHEDULE_CHANGE";
  if (up.includes("RETAILER")) return "RETAILER_APPROVAL";
  if (category === "BROADCASTS") return "BROADCAST";
  return "ORDER_UPDATE";
}

function mapNotificationRow(row: NotificationRow): AdminNotification {
  return {
    id: row.id,
    type: mapEventType(row.event_type, row.category),
    title: row.title_en,
    message: row.body_en,
    timestamp: row.created_at,
    isRead: row.is_read,
    priority: row.priority,
    category: row.category,
    targetAudience:
      row.recipient_role === "RETAILER"
        ? row.recipient_user_id
          ? "Targeted Retailer"
          : "All Approved Retailers"
        : "Admin Operations",
    referenceId: row.reference_id ?? undefined,
  };
}

export class SupabaseNotificationsRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  async listNotifications(
    query: NotificationListQuery
  ): Promise<AdminNotification[]> {
    let req = this.supabase
      .from("notifications")
      .select(
        "id, recipient_user_id, recipient_role, category, priority, event_type, title_en, body_en, reference_id, action_route, is_read, created_at"
      )
      .order("created_at", { ascending: false })
      .limit(100);

    if (query.category && query.category !== "ALL") {
      req = req.eq("category", query.category);
    }

    if (query.unreadOnly) {
      req = req.eq("is_read", false);
    }

    if (query.search && query.search.trim()) {
      const clean = query.search.trim().replace(/[%_,]/g, "");
      req = req.or(
        `title_en.ilike.%${clean}%,body_en.ilike.%${clean}%,reference_id.ilike.%${clean}%`
      );
    }

    const { data, error } = await req;
    if (error) throw new Error(error.message);
    return ((data ?? []) as NotificationRow[]).map(mapNotificationRow);
  }

  async listApprovedRetailerTargets(): Promise<
    Array<{ id: string; userId: string; businessName: string; area: string }>
  > {
    const { data, error } = await this.supabase
      .from("retailers")
      .select("id, user_id, business_name, area")
      .eq("approval_status", "APPROVED")
      .order("business_name", { ascending: true })
      .limit(200);

    if (error) throw new Error(error.message);
    return (data ?? []).map((r) => ({
      id: r.id as string,
      userId: r.user_id as string,
      businessName: r.business_name as string,
      area: r.area as string,
    }));
  }

  async markAsRead(id: string): Promise<void> {
    const { error } = await this.supabase
      .from("notifications")
      .update({ is_read: true, read_at: new Date().toISOString() })
      .eq("id", id);

    if (error) throw new Error(error.message);
  }

  async markAllAsRead(): Promise<void> {
    const { error } = await this.supabase
      .from("notifications")
      .update({ is_read: true, read_at: new Date().toISOString() })
      .eq("recipient_role", "ADMIN")
      .eq("is_read", false);

    if (error) throw new Error(error.message);
  }

  async sendBroadcast(params: SendAdminBroadcastParams): Promise<number> {
    const title = params.title.trim();
    const body = params.message.trim();

    if (params.audience === "ALL_RETAILERS") {
      const { error } = await this.supabase.from("notifications").insert({
        recipient_user_id: null,
        recipient_role: "RETAILER",
        category: "BROADCASTS",
        priority: params.priority,
        event_type: "ADMIN_BROADCAST",
        title_en: title,
        body_en: body,
        action_route: "/notifications",
      });
      if (error) throw new Error(error.message);
      return 1;
    }

    if (params.audience === "SPECIFIC_RETAILER") {
      if (!params.targetRetailerUserId) {
        throw new Error("Please select a target retailer.");
      }
      const { error } = await this.supabase.from("notifications").insert({
        recipient_user_id: params.targetRetailerUserId,
        recipient_role: "RETAILER",
        category: "BROADCASTS",
        priority: params.priority,
        event_type: "ADMIN_TARGETED_ALERT",
        title_en: title,
        body_en: body,
        action_route: "/notifications",
      });
      if (error) throw new Error(error.message);
      return 1;
    }

    // PENDING_PAYMENT_ONLY
    const { data: blockedRows, error: fetchErr } = await this.supabase
      .from("retailers")
      .select("user_id")
      .eq("approval_status", "APPROVED")
      .eq("has_pending_payment_block", true);

    if (fetchErr) throw new Error(fetchErr.message);

    const targets = (blockedRows ?? []).map((r) => r.user_id as string);
    if (targets.length === 0) {
      throw new Error("No retailers currently have an active pending-payment block.");
    }

    const inserts = targets.map((uid) => ({
      recipient_user_id: uid,
      recipient_role: "RETAILER",
      category: "PAYMENTS",
      priority: params.priority,
      event_type: "PENDING_PAYMENT_REMINDER",
      title_en: title,
      body_en: body,
      action_route: "/orders",
    }));

    const { error: insertErr } = await this.supabase
      .from("notifications")
      .insert(inserts);
    if (insertErr) throw new Error(insertErr.message);
    return inserts.length;
  }

  subscribeToNotifications(onChange: () => void): () => void {
    const channel = this.supabase
      .channel(nextRealtimeChannelName("admin-notifications-sync"))
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "notifications" },
        () => onChange()
      )
      .subscribe();

    return () => {
      void this.supabase.removeChannel(channel);
    };
  }
}
