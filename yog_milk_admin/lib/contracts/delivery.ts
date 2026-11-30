import { DeliveryStatus } from "./order";

export interface DeliveryConsignment {
  id: string; // e.g. "YMD-2026-000142"
  orderId: string;
  orderCode: string;
  retailerId: string;
  retailerName: string;
  retailerPhone: string;
  deliveryAddress: string;
  area: string;
  driverName: string;
  driverPhone: string;
  commonVanInfo: string; // Simple common van label (e.g. "Yog Milk Delivery Van")
  cratesCount: number;
  itemsSummary: string;
  orderTotal: number;
  paymentMethod: "COD" | "ONLINE";
  deliveryStatus: DeliveryStatus;
  scheduledSlot: string; // "Dawn 05:30 – 07:00 AM"
  estimatedDeliveryTime?: string;
  deliveredAt?: string;
  failureReason?: string;
  followUpAction?: string;
  dispatchNotes?: string;
}

export interface DeliveryRepository {
  getConsignments(): Promise<DeliveryConsignment[]>;
  assignDriver(
    orderId: string,
    driverName: string,
    driverPhone: string,
    commonVanInfo: string
  ): Promise<void>;
  updateDeliveryStatus(
    consignmentId: string,
    status: DeliveryStatus,
    adminName: string,
    payload?: {
      failureReason?: string;
      followUpAction?: string;
      notes?: string;
    }
  ): Promise<void>;
}
