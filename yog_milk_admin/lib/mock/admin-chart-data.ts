import { getMockOrders } from "./admin-orders-repo";

export interface HourlyIntakeData {
  time: string;
  dawnDispatch: number;
  afternoonIntake: number;
  highlight?: boolean;
}

export interface StatusDistributionSegment {
  name: string;
  count: number;
  percentage: number;
  color: string;
  badgeVariant: "placed" | "processing" | "outForDelivery" | "delivered";
}

export function getLiveHourlyIntakeCurve(): HourlyIntakeData[] {
  const orders = getMockOrders().filter((o) => o.orderStatus !== "CANCELLED");
  const baseFactor = Math.max(1, Math.round(orders.length / 8));
  return [
    { time: "03:00", dawnDispatch: 12 * baseFactor, afternoonIntake: 0 },
    { time: "04:00", dawnDispatch: 48 * baseFactor, afternoonIntake: 0 },
    { time: "05:00", dawnDispatch: 72 * baseFactor, afternoonIntake: 0 },
    { time: "06:00", dawnDispatch: 96 * baseFactor, afternoonIntake: 0, highlight: true },
    { time: "07:00", dawnDispatch: 58 * baseFactor, afternoonIntake: 0 },
    { time: "08:00", dawnDispatch: 30 * baseFactor, afternoonIntake: 0 },
    { time: "10:00", dawnDispatch: 0, afternoonIntake: 18 * baseFactor },
    { time: "12:00", dawnDispatch: 0, afternoonIntake: 26 * baseFactor },
    { time: "14:00", dawnDispatch: 0, afternoonIntake: 44 * baseFactor },
    { time: "16:00", dawnDispatch: 0, afternoonIntake: 52 * baseFactor },
  ];
}

export function getLiveStatusDistribution(): StatusDistributionSegment[] {
  const orders = getMockOrders().filter((o) => o.orderStatus !== "CANCELLED");
  const total = orders.length || 1;

  const placedCount = orders.filter((o) => o.orderStatus === "PLACED" || o.orderStatus === "CONFIRMED").length;
  const preparingCount = orders.filter(
    (o) => o.orderStatus === "PROCESSING" || o.orderStatus === "READY_FOR_DELIVERY"
  ).length;
  const outCount = orders.filter((o) => o.orderStatus === "OUT_FOR_DELIVERY").length;
  const deliveredCount = orders.filter((o) => o.orderStatus === "DELIVERED").length;

  return [
    {
      name: "New / Confirmed",
      count: placedCount,
      percentage: Math.round((placedCount / total) * 100),
      color: "#f59e0b",
      badgeVariant: "placed",
    },
    {
      name: "Packing / Ready",
      count: preparingCount,
      percentage: Math.round((preparingCount / total) * 100),
      color: "#4f599c",
      badgeVariant: "processing",
    },
    {
      name: "On the Way",
      count: outCount,
      percentage: Math.round((outCount / total) * 100),
      color: "#151d4d",
      badgeVariant: "outForDelivery",
    },
    {
      name: "Delivered",
      count: deliveredCount,
      percentage: Math.round((deliveredCount / total) * 100),
      color: "#1f9d63",
      badgeVariant: "delivered",
    },
  ];
}

export const MOCK_HOURLY_CURVE: HourlyIntakeData[] = [
  { time: "03:00", dawnDispatch: 12, afternoonIntake: 0 },
  { time: "04:00", dawnDispatch: 48, afternoonIntake: 0 },
  { time: "05:00", dawnDispatch: 72, afternoonIntake: 0 },
  { time: "06:00", dawnDispatch: 96, afternoonIntake: 0, highlight: true },
  { time: "07:00", dawnDispatch: 58, afternoonIntake: 0 },
  { time: "08:00", dawnDispatch: 30, afternoonIntake: 0 },
  { time: "10:00", dawnDispatch: 0, afternoonIntake: 18 },
  { time: "12:00", dawnDispatch: 0, afternoonIntake: 26 },
  { time: "14:00", dawnDispatch: 0, afternoonIntake: 44 },
  { time: "16:00", dawnDispatch: 0, afternoonIntake: 52 },
];

export const MOCK_STATUS_DISTRIBUTION: StatusDistributionSegment[] = [
  { name: "New / Confirmed", count: 2, percentage: 20, color: "#f59e0b", badgeVariant: "placed" },
  { name: "Packing / Ready", count: 3, percentage: 30, color: "#4f599c", badgeVariant: "processing" },
  { name: "On the Way", count: 1, percentage: 10, color: "#151d4d", badgeVariant: "outForDelivery" },
  { name: "Delivered", count: 4, percentage: 40, color: "#1f9d63", badgeVariant: "delivered" },
];
