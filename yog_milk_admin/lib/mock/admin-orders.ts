import { Order } from "../contracts/order";
import { getMockOrders } from "./admin-orders-repo";

export function getLiveRecentOrders(): Order[] {
  return getMockOrders();
}

export const MOCK_ADMIN_RECENT_ORDERS: Order[] = getMockOrders();
