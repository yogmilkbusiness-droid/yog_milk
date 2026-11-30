import {
  AdminNotification,
  AdminNotificationType,
  BroadcastAnnouncementInput,
  NotificationPriority,
} from "@/lib/contracts/notification";
import {
  dispatchMockStoreUpdate,
  readStorageJson,
  writeStorageJson,
} from "./store-sync";

const NOTIFICATIONS_STORAGE_KEY = "yog_milk_admin_notifications_v2";

let notificationsStore: AdminNotification[] = [
  {
    id: "NOTIF-001",
    type: "ORDER_NEW",
    title: "New Morning Order Received",
    message: "Om Sai Dairy & Sweets (Kothrud) placed Order #YM-2026-8841 for ₹3,218.00.",
    timestamp: "2026-10-31T09:15:00Z",
    isRead: false,
    priority: "HIGH",
    category: "ORDERS",
    referenceId: "YM-2026-8841",
    metadata: { orderCode: "YM-2026-8841", retailer: "Om Sai Dairy & Sweets", amount: 3218 },
  },
  {
    id: "NOTIF-002",
    type: "PAYMENT_PENDING_COD",
    title: "Cash Payment Waiting for Confirmation",
    message: "Driver Santosh Jadhav collected cash for Shree Krishna Milk Centre. ₹3,600.00 needs to be marked paid.",
    timestamp: "2026-10-31T08:45:00Z",
    isRead: false,
    priority: "URGENT",
    category: "PAYMENTS",
    referenceId: "PAY-2026-004",
    metadata: { retailer: "Shree Krishna Milk Centre", pendingAmount: 3600, route: "Pune West" },
  },
  {
    id: "NOTIF-003",
    type: "PAYMENT_RECEIVED",
    title: "Razorpay Online Payment Confirmed",
    message: "₹2,720.00 settled via UPI QR for Order #ORD-2026-1040 (Mauli Milk Dairy, Hadapsar). Reference: TXN-RZP-902148.",
    timestamp: "2026-10-31T08:20:00Z",
    isRead: true,
    priority: "NORMAL",
    category: "PAYMENTS",
    referenceId: "TXN-RZP-902148",
  },
  {
    id: "NOTIF-004",
    type: "PAYMENT_FAILED",
    title: "Interrupted UPI Payment Attempt",
    message: "Jai Malhar Milk Bar initiated payment for ₹4,200.00 but transaction timed out at bank gateway. Retailer alerted.",
    timestamp: "2026-10-31T07:50:00Z",
    isRead: false,
    priority: "HIGH",
    category: "PAYMENTS",
    referenceId: "ORD-2026-1038",
  },
  {
    id: "NOTIF-005",
    type: "DELIVERY_UPDATE",
    title: "Dawn Dispatch Run Completed Successfully",
    message: "Route #1 (Kothrud - Karve Road) completed 18 of 18 delivery drops on time at 07:12 AM. Driver: Ramesh Shinde.",
    timestamp: "2026-10-31T07:15:00Z",
    isRead: true,
    priority: "NORMAL",
    category: "DELIVERIES",
    referenceId: "DEL-2026-001",
  },
  {
    id: "NOTIF-006",
    type: "RETAILER_APPROVAL",
    title: "New Commercial Retailer Pending Verification",
    message: "Ganesh Dairy Farm (Warje Malwadi) uploaded FSSAI registration & shop establishment certificate for verification.",
    timestamp: "2026-10-30T16:40:00Z",
    isRead: false,
    priority: "HIGH",
    category: "SYSTEM",
    referenceId: "RET-8846",
  },
  {
    id: "NOTIF-007",
    type: "PRODUCT_AVAILABLE",
    title: "Artisanal A2 Gir Cow Ghee Stock Replenished",
    message: "Batch #GHEE-OCT-26 (500 units, 500ml glass jars) certified by quality lab and published to retailer catalog.",
    timestamp: "2026-10-30T14:10:00Z",
    isRead: true,
    priority: "NORMAL",
    category: "SYSTEM",
    referenceId: "PROD-A2-GHEE",
  },
  {
    id: "NOTIF-008",
    type: "SCHEDULE_CHANGE",
    title: "Ordering Window Operational Gate Adjustment",
    message: "Operational window closing time confirmed at 17:00 IST. Evening cutoff buffer locked at 30 minutes.",
    timestamp: "2026-10-30T11:00:00Z",
    isRead: true,
    priority: "LOW",
    category: "SYSTEM",
  },
  {
    id: "NOTIF-009",
    type: "BROADCAST",
    title: "Dawn Logistics Notice: Diwali Dispatch Timings",
    message: "System broadcast sent to all 28 active retailers regarding uninterrupted dawn milk dispatches during festive week.",
    timestamp: "2026-10-29T10:00:00Z",
    isRead: true,
    priority: "NORMAL",
    category: "BROADCASTS",
    targetAudience: "All Retailers (Maharashtra Central)",
  },
  {
    id: "NOTIF-010",
    type: "ORDER_UPDATE",
    title: "Order Processed & Staged in Cold Room #2",
    message: "Order #ORD-2026-1041 transitioned to READY_FOR_DELIVERY. 80L Cow Milk packed in insulated crates.",
    timestamp: "2026-10-29T08:30:00Z",
    isRead: true,
    priority: "NORMAL",
    category: "ORDERS",
    referenceId: "ORD-2026-1041",
  },
];

export function getMockNotifications(): AdminNotification[] {
  const stored = readStorageJson<AdminNotification[]>(NOTIFICATIONS_STORAGE_KEY);
  if (stored && Array.isArray(stored) && stored.length > 0) {
    notificationsStore = stored;
  }
  return [...notificationsStore];
}

export function addMockNotification(input: {
  type: AdminNotificationType;
  title: string;
  message: string;
  priority?: NotificationPriority;
  category: "ORDERS" | "DELIVERIES" | "PAYMENTS" | "SYSTEM" | "BROADCASTS";
  targetAudience?: string;
  referenceId?: string;
  metadata?: Record<string, string | number | boolean>;
}): AdminNotification {
  const current = getMockNotifications();
  const created: AdminNotification = {
    id: `NOTIF-${Date.now().toString().slice(-6)}-${Math.floor(Math.random() * 90 + 10)}`,
    type: input.type,
    title: input.title,
    message: input.message,
    timestamp: new Date().toISOString(),
    isRead: false,
    priority: input.priority || "NORMAL",
    category: input.category,
    targetAudience: input.targetAudience,
    referenceId: input.referenceId,
    metadata: input.metadata,
  };
  notificationsStore = [created, ...current];
  writeStorageJson(NOTIFICATIONS_STORAGE_KEY, notificationsStore);
  dispatchMockStoreUpdate("notifications");
  return created;
}

export function markMockNotificationAsRead(id: string): void {
  notificationsStore = getMockNotifications().map((n) =>
    n.id === id ? { ...n, isRead: true } : n
  );
  writeStorageJson(NOTIFICATIONS_STORAGE_KEY, notificationsStore);
  dispatchMockStoreUpdate("notifications");
}

export function markAllMockNotificationsAsRead(): void {
  notificationsStore = getMockNotifications().map((n) => ({ ...n, isRead: true }));
  writeStorageJson(NOTIFICATIONS_STORAGE_KEY, notificationsStore);
  dispatchMockStoreUpdate("notifications");
}

export function sendMockBroadcastAnnouncement(
  input: BroadcastAnnouncementInput
): AdminNotification {
  const newBroadcast: AdminNotification = {
    id: `NOTIF-BC-${Date.now().toString().slice(-6)}`,
    type: "BROADCAST",
    title: input.title,
    message: input.message,
    timestamp: new Date().toISOString(),
    isRead: false,
    priority: input.priority,
    category: "BROADCASTS",
    targetAudience:
      input.targetAudience === "ALL_RETAILERS"
        ? "All Active Retailers (Pune & Suburbs)"
        : input.targetAudience === "ROUTE_PUNE_EAST"
        ? "Pune East & Hadapsar"
        : input.targetAudience === "ROUTE_PUNE_WEST"
        ? "Kothrud & Karve Nagar"
        : "Retailers with Payment Due First",
  };

  notificationsStore = [newBroadcast, ...getMockNotifications()];
  writeStorageJson(NOTIFICATIONS_STORAGE_KEY, notificationsStore);
  dispatchMockStoreUpdate("notifications");
  return newBroadcast;
}

