import { getMockNotifications } from "./admin-notifications-repo";

export interface AdminNotification {
  id: string;
  category: "RISK_ALERT" | "COD_PENDING" | "GATE_SCHEDULE" | "LOGISTICS" | "PAYMENT_ISSUE";
  severity: "urgent" | "warning" | "info" | "neutral";
  title: string;
  entity: string;
  description: string;
  actionText: string;
  actionHref: string;
  timestamp: string;
  read: boolean;
}

function formatRelTime(ts: string): string {
  const dt = new Date(ts);
  if (Number.isNaN(dt.getTime())) return ts;
  const diffMins = Math.floor((Date.now() - dt.getTime()) / 60000);
  if (diffMins >= 0 && diffMins < 1) return "Just now";
  if (diffMins >= 1 && diffMins < 60) return `${diffMins}m ago`;
  const diffHours = Math.floor(diffMins / 60);
  if (diffHours >= 1 && diffHours < 24) return `${diffHours}h ago`;
  return dt.toLocaleDateString("en-IN", { day: "2-digit", month: "short" });
}

export function getLiveAdminNotifications(): AdminNotification[] {
  const items = getMockNotifications();
  return items.map((item) => {
    let category: AdminNotification["category"] = "LOGISTICS";
    let actionHref = "/orders";
    let actionText = "Open Orders →";

    if (item.category === "PAYMENTS" || item.type.startsWith("PAYMENT")) {
      category = item.type === "PAYMENT_FAILED" ? "PAYMENT_ISSUE" : "COD_PENDING";
      actionHref = "/payments";
      actionText = "Check Payments →";
    } else if (item.type === "SCHEDULE_CHANGE") {
      category = "GATE_SCHEDULE";
      actionHref = "/schedule";
      actionText = "Ordering Hours →";
    } else if (item.type === "RETAILER_APPROVAL") {
      category = "RISK_ALERT";
      actionHref = "/retailers";
      actionText = "View Retailers →";
    } else if (item.category === "DELIVERIES") {
      category = "LOGISTICS";
      actionHref = "/deliveries";
      actionText = "View Deliveries →";
    }

    const severity: AdminNotification["severity"] =
      item.priority === "URGENT"
        ? "urgent"
        : item.priority === "HIGH"
        ? "warning"
        : item.priority === "NORMAL"
        ? "info"
        : "neutral";

    return {
      id: item.id,
      category,
      severity,
      title: item.title,
      entity: item.referenceId || item.targetAudience || "Operations",
      description: item.message,
      actionText,
      actionHref,
      timestamp: formatRelTime(item.timestamp),
      read: item.isRead,
    };
  });
}

export const MOCK_ADMIN_NOTIFICATIONS: AdminNotification[] = [];
