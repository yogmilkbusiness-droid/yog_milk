import { SupabaseClient } from "@supabase/supabase-js";
import { DeliveryStatus, OrderStatus } from "@/lib/contracts/order";
import { AdminRole } from "@/lib/contracts/settings";
import {
  DeliveryHistoryItem,
  DeliveryListQuery,
  DeliveryListResult,
  SupabaseDeliveriesRepository,
} from "@/lib/repositories/deliveries-repository";

export class DeliveriesService {
  private readonly repo: SupabaseDeliveriesRepository;

  constructor(supabase: SupabaseClient) {
    this.repo = new SupabaseDeliveriesRepository(supabase);
  }

  async listDeliveries(query: DeliveryListQuery): Promise<DeliveryListResult> {
    return this.repo.listDeliveries(query);
  }

  async getDeliveryHistory(deliveryId: string): Promise<DeliveryHistoryItem[]> {
    return this.repo.getDeliveryHistory(deliveryId);
  }

  async getRecentDrivers(): Promise<
    Array<{ name: string; phone: string; vanInfo: string }>
  > {
    return this.repo.getRecentDrivers();
  }

  canRoleAssignDriver(
    role: AdminRole | null | undefined,
    orderStatus: OrderStatus,
    deliveryStatus: DeliveryStatus
  ): boolean {
    if (role !== "SUPER_ADMIN" && role !== "DISPATCH_COORDINATOR") return false;
    if (deliveryStatus === "DELIVERED" || deliveryStatus === "RETURNED") {
      return false;
    }
    return (
      orderStatus === "READY_FOR_DELIVERY" ||
      orderStatus === "OUT_FOR_DELIVERY" ||
      orderStatus === "DELIVERY_FAILED"
    );
  }

  getPermittedNextStatuses(
    role: AdminRole | null | undefined,
    currentStatus: DeliveryStatus,
    hasDriverAssigned: boolean
  ): DeliveryStatus[] {
    if (!role || !hasDriverAssigned) return [];
    const isDispatchOrSuper =
      role === "SUPER_ADMIN" || role === "DISPATCH_COORDINATOR";
    const isWarehouse = role === "WAREHOUSE_SUPERVISOR";

    if (!isDispatchOrSuper && !isWarehouse) return [];

    if (isWarehouse && !isDispatchOrSuper) {
      return currentStatus === "ASSIGNED" ? ["PICKED_UP"] : [];
    }

    switch (currentStatus) {
      case "ASSIGNED":
        return ["PICKED_UP", "DELIVERY_FAILED"];
      case "PICKED_UP":
        return ["OUT_FOR_DELIVERY", "DELIVERY_FAILED"];
      case "OUT_FOR_DELIVERY":
        return ["DELIVERED", "DELIVERY_FAILED"];
      case "DELIVERY_FAILED":
        return ["ASSIGNED", "RETURNED"];
      default:
        return [];
    }
  }

  async assignDriver(
    orderId: string,
    driverName: string,
    driverPhone: string,
    commonVanInfo: string
  ): Promise<void> {
    await this.repo.assignDriver(orderId, driverName, driverPhone, commonVanInfo);
  }

  async updateDeliveryStatus(
    deliveryId: string,
    newStatus: DeliveryStatus,
    payload?: {
      failureReason?: string;
      followUpAction?: string;
      notes?: string;
    }
  ): Promise<void> {
    await this.repo.updateDeliveryStatus(deliveryId, newStatus, payload);
  }

  subscribeToDeliveries(onEvent: () => void): () => void {
    return this.repo.subscribeToDeliveries(onEvent);
  }
}
