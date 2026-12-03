import { SupabaseClient } from "@supabase/supabase-js";
import { AdminNotification } from "@/lib/contracts/notification";
import { AdminRole } from "@/lib/contracts/settings";
import {
  NotificationListQuery,
  SendAdminBroadcastParams,
  SupabaseNotificationsRepository,
} from "@/lib/repositories/notifications-repository";

export class NotificationsService {
  private readonly repo: SupabaseNotificationsRepository;

  constructor(supabase: SupabaseClient) {
    this.repo = new SupabaseNotificationsRepository(supabase);
  }

  canBroadcast(role: AdminRole | null | undefined): boolean {
    return role === "SUPER_ADMIN" || role === "DISPATCH_COORDINATOR";
  }

  async listNotifications(
    query: NotificationListQuery
  ): Promise<AdminNotification[]> {
    return this.repo.listNotifications(query);
  }

  async listApprovedRetailerTargets() {
    return this.repo.listApprovedRetailerTargets();
  }

  async markAsRead(id: string): Promise<void> {
    await this.repo.markAsRead(id);
  }

  async markAllAsRead(): Promise<void> {
    await this.repo.markAllAsRead();
  }

  async sendBroadcast(params: SendAdminBroadcastParams): Promise<number> {
    if (!params.title.trim()) {
      throw new Error("Announcement title is required.");
    }
    if (!params.message.trim()) {
      throw new Error("Announcement message body is required.");
    }
    return this.repo.sendBroadcast(params);
  }

  subscribeToNotifications(onChange: () => void): () => void {
    return this.repo.subscribeToNotifications(onChange);
  }
}
