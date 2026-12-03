import { SupabaseClient } from "@supabase/supabase-js";
import { Order, OrderStatus } from "@/lib/contracts/order";
import { AdminRole } from "@/lib/contracts/settings";
import {
  OrderListQuery,
  OrderListResult,
  SupabaseOrdersRepository,
} from "@/lib/repositories/orders-repository";

export class OrdersService {
  private readonly repo: SupabaseOrdersRepository;

  constructor(supabase: SupabaseClient) {
    this.repo = new SupabaseOrdersRepository(supabase);
  }

  async listOrders(query: OrderListQuery): Promise<OrderListResult> {
    return this.repo.listOrders(query);
  }

  async getOrderDetails(idOrCode: string): Promise<Order | null> {
    return this.repo.getOrderById(idOrCode);
  }

  canRolePerformTransition(
    role: AdminRole | null | undefined,
    fromStatus: OrderStatus,
    toStatus: OrderStatus
  ): boolean {
    if (!role) return false;
    if (role === "SUPER_ADMIN") return true;

    if (fromStatus === "PLACED" && toStatus === "CONFIRMED") {
      return role === "DISPATCH_COORDINATOR";
    }
    if (
      (fromStatus === "CONFIRMED" && toStatus === "PROCESSING") ||
      (fromStatus === "PROCESSING" && toStatus === "READY_FOR_DELIVERY")
    ) {
      return role === "WAREHOUSE_SUPERVISOR";
    }
    if (toStatus === "CANCELLED") {
      return role === "DISPATCH_COORDINATOR";
    }
    return false;
  }

  async advanceOrderStatus(
    orderId: string,
    newStatus: OrderStatus,
    notes?: string
  ): Promise<void> {
    if (
      newStatus !== "CONFIRMED" &&
      newStatus !== "PROCESSING" &&
      newStatus !== "READY_FOR_DELIVERY"
    ) {
      throw new Error(
        "Only CONFIRMED, PROCESSING, and READY_FOR_DELIVERY are supported here. Delivery milestones belong to Delivery Dispatch."
      );
    }
    await this.repo.advanceOrderStatus(orderId, newStatus, notes);
  }

  async cancelOrder(orderId: string, reason: string): Promise<void> {
    if (!reason.trim()) {
      throw new Error("A cancellation reason is required.");
    }
    await this.repo.cancelOrder(orderId, reason);
  }

  subscribeToOrders(onOrderEvent: () => void): () => void {
    return this.repo.subscribeToOrders(onOrderEvent);
  }
}
