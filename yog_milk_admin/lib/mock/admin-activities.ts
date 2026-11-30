import { getMockAuditLogs } from "./admin-audit-repo";

export interface AdminActivity {
  id: string;
  timestamp: string;
  category: "PAYMENT" | "LOGISTICS" | "ORDER" | "SCHEDULE" | "RETAILER" | "SECURITY";
  title: string;
  description: string;
  adminName: string;
  adminRole: string;
  badgeVariant?:
    | "placed"
    | "confirmed"
    | "processing"
    | "ready"
    | "outForDelivery"
    | "delivered"
    | "pending"
    | "paid"
    | "cancelled";
}

function formatActivityTime(isoOrText: string): string {
  const dt = new Date(isoOrText);
  if (Number.isNaN(dt.getTime())) return isoOrText;
  const diffMins = Math.floor((Date.now() - dt.getTime()) / 60000);
  if (diffMins >= 0 && diffMins < 1) return "Just now";
  if (diffMins >= 1 && diffMins < 60) return `${diffMins}m ago`;
  return dt.toLocaleString("en-IN", {
    day: "2-digit",
    month: "short",
    hour: "2-digit",
    minute: "2-digit",
  });
}

export function getLiveAdminActivities(): AdminActivity[] {
  const logs = getMockAuditLogs();
  return logs.slice(0, 8).map((log) => {
    let category: AdminActivity["category"] = "SECURITY";
    let badgeVariant: AdminActivity["badgeVariant"] = "confirmed";

    if (log.action === "PAYMENT_RECORDED") {
      category = "PAYMENT";
      badgeVariant = "paid";
    } else if (log.action === "DELIVERY_ASSIGNED" || log.action === "DELIVERY_STATUS_CHANGED") {
      category = "LOGISTICS";
      badgeVariant = log.newValue.includes("DELIVERED") ? "delivered" : "outForDelivery";
    } else if (log.action === "ORDER_CONFIRMED" || log.action === "ORDER_CANCELLED") {
      category = "ORDER";
      badgeVariant = log.action === "ORDER_CANCELLED" ? "cancelled" : "confirmed";
    } else if (log.action === "SCHEDULE_UPDATED") {
      category = "SCHEDULE";
      badgeVariant = "confirmed";
    } else if (log.action === "RETAILER_APPROVED" || log.action === "RETAILER_SUSPENDED") {
      category = "RETAILER";
      badgeVariant = log.action === "RETAILER_APPROVED" ? "delivered" : "cancelled";
    }

    return {
      id: log.id,
      timestamp: formatActivityTime(log.timestamp),
      category,
      title: log.actionLabel,
      description: `${log.affectedRecord.name ? `${log.affectedRecord.name} (${log.affectedRecord.id})` : log.affectedRecord.id} · ${log.newValue}`,
      adminName: log.actor.name,
      adminRole: log.actor.role,
      badgeVariant,
    };
  });
}

export const MOCK_ADMIN_ACTIVITIES: AdminActivity[] = [
  {
    id: "act-01",
    timestamp: "10 mins ago",
    category: "PAYMENT",
    title: "Cash Payment Recorded",
    description: "₹2,550 recorded for Panchavati Retail (YM-2026-000138)",
    adminName: "Sunita Deshmukh",
    adminRole: "Accounts Executive",
    badgeVariant: "paid",
  },
  {
    id: "act-02",
    timestamp: "24 mins ago",
    category: "LOGISTICS",
    title: "Morning Delivery Started",
    description: "56 crates sent out with delivery drivers from Nashik Hub",
    adminName: "Vikram Mehta",
    adminRole: "Operations Lead",
    badgeVariant: "outForDelivery",
  },
];
