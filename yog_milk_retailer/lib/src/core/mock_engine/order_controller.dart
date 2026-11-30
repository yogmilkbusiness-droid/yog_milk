import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'auth_controller.dart';
import 'cart_controller.dart';
import 'catalog_controller.dart';
import 'contracts/catalog_repository.dart';
import 'contracts/notification_repository.dart';
import 'contracts/order_repository.dart';
import 'contracts/payment_repository.dart';
import 'invoice_controller.dart';
import 'notification_controller.dart';
import 'payment_controller.dart';
import 'persistence/mock_storage_service.dart';
import 'seed/mock_orders.dart';

/// StateNotifier managing mutable order collection in-memory.
class OrdersNotifier extends StateNotifier<List<OrderEntity>> {
  final Ref? _ref;

  OrdersNotifier([this._ref]) : super(List<OrderEntity>.from(mockInitialOrdersList)) {
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final saved = await MockStorageService.getOrders();
    if (saved != null && saved.isNotEmpty) {
      state = saved;
    }
  }

  void _persist() {
    MockStorageService.saveOrders(state);
  }

  /// Creates a new order from cart contents and appends to in-memory state.
  OrderEntity createOrder({
    required List<CartItemEntity> cartItems,
    required String paymentMethod, // "COD" | "RAZORPAY_ONLINE"
    required String deliveryAddress,
    String? specialInstructions,
    bool isOnlinePaid = false,
  }) {
    final maxExistingSuffix = state.fold<int>(8841, (maxVal, o) {
      final match = RegExp(r'(\d+)$').firstMatch(o.orderCode);
      final parsed = match != null ? int.tryParse(match.group(1)!) : null;
      if (parsed != null && parsed < 900000 && parsed > maxVal) {
        return parsed;
      }
      return maxVal;
    });
    final newOrderNum = maxExistingSuffix + 1;
    final orderCode = 'YM-2026-$newOrderNum';
    final deliveryRef = 'YMD-2026-$newOrderNum';
    final invoiceNum = 'INV-2026-${1050 + state.length + 1}';

    final orderItems = cartItems
        .map(
          (c) => OrderItemEntity(
            productId: c.productId,
            productName: c.productName,
            packSize: c.packSize,
            quantity: c.quantity,
            crateCount: c.crateCount,
            unitPrice: c.unitPrice,
            lineTotal: c.lineTotal,
          ),
        )
        .toList();

    final subtotal = orderItems.fold<double>(
      0.0,
      (sum, item) => sum + item.lineTotal,
    );
    final deliveryFee = subtotal >= 3000.0 ? 0.00 : 50.00;
    final totalPayable = subtotal + deliveryFee;

    final now = DateTime.now();

    final newOrder = OrderEntity(
      id: 'ord-$newOrderNum',
      orderCode: orderCode,
      orderDate: now,
      orderStatus: OrderLifecycleStatus.placed,
      paymentStatus: isOnlinePaid
          ? PaymentLifecycleStatus.paid
          : PaymentLifecycleStatus.pending,
      deliveryStatus: DeliveryLifecycleStatus.notAssigned,
      paymentMethod: paymentMethod,
      items: orderItems,
      subtotal: subtotal,
      deliveryCharge: deliveryFee,
      totalPayable: totalPayable,
      deliveryAddress: deliveryAddress,
      deliveryReference: deliveryRef,
      specialInstructions: specialInstructions ?? 'Insulated drop crate outside store shutter.',
      invoiceNumber: invoiceNum,
      statusHistory: [
        OrderStatusHistoryEntry(
          timestamp: now,
          title: 'Order Placed',
          description: isOnlinePaid
              ? 'Morning order confirmed · Paid online via Razorpay.'
              : 'Morning order placed · Cash on Delivery at drop.',
          isCompleted: true,
        ),
        OrderStatusHistoryEntry(
          timestamp: now.add(const Duration(minutes: 5)),
          title: 'Stock Reserved',
          description: 'Items reserved in cold room at depot.',
          isCompleted: false,
        ),
        OrderStatusHistoryEntry(
          timestamp: now.add(const Duration(hours: 4)),
          title: 'Fresh Milk Packed',
          description: 'Packed chilled at 4°C.',
          isCompleted: false,
        ),
        OrderStatusHistoryEntry(
          timestamp: now.add(const Duration(hours: 8)),
          title: 'Out for Morning Delivery',
          description: 'Scheduled for early morning 5:30 AM drop.',
          isCompleted: false,
        ),
        OrderStatusHistoryEntry(
          timestamp: now.add(const Duration(hours: 10)),
          title: 'Delivered',
          description: 'Doorstep drop-off at store.',
          isCompleted: false,
        ),
      ],
      deliveryHistory: [
        DeliveryStatusHistoryEntry(
          timestamp: now,
          status: DeliveryLifecycleStatus.notAssigned,
          title: 'Not assigned',
          description: 'Order received and queued for driver assignment.',
          isCompleted: true,
        ),
        DeliveryStatusHistoryEntry(
          timestamp: now.add(const Duration(hours: 2)),
          status: DeliveryLifecycleStatus.assigned,
          title: 'Assigned',
          description: 'Delivery driver will be assigned prior to dawn dispatch.',
          isCompleted: false,
        ),
        DeliveryStatusHistoryEntry(
          timestamp: now.add(const Duration(hours: 6)),
          status: DeliveryLifecycleStatus.pickedUp,
          title: 'Picked up',
          description: 'Crates picked up for morning delivery.',
          isCompleted: false,
        ),
        DeliveryStatusHistoryEntry(
          timestamp: now.add(const Duration(hours: 8)),
          status: DeliveryLifecycleStatus.outForDelivery,
          title: 'Out for delivery',
          description: 'En-route to drop point.',
          note: 'Chilled at 4°C in insulated dairy crate.',
          isCompleted: false,
        ),
        DeliveryStatusHistoryEntry(
          timestamp: now.add(const Duration(hours: 10)),
          status: DeliveryLifecycleStatus.delivered,
          title: 'Delivered',
          description: 'Drop confirmation and crate inspection.',
          isCompleted: false,
        ),
      ],
    );

    // Prepend to top of list
    state = [newOrder, ...state];
    _persist();
    return newOrder;
  }

  /// Cancels an active order before delivery dispatch and syncs payment/invoice/block state.
  OrderEntity? cancelOrder(String orderId) {
    final index = state.indexWhere((o) => o.id == orderId || o.orderCode == orderId);
    if (index < 0) return null;

    final target = state[index];
    if (!target.isOrderActive ||
        target.orderStatus == OrderLifecycleStatus.outForDelivery ||
        target.orderStatus == OrderLifecycleStatus.delivered ||
        target.orderStatus == OrderLifecycleStatus.cancelled) {
      return null;
    }

    final updated = target.copyWith(
      orderStatus: OrderLifecycleStatus.cancelled,
      deliveryStatus: DeliveryLifecycleStatus.failed,
      statusHistory: [
        ...target.statusHistory,
        OrderStatusHistoryEntry(
          timestamp: DateTime.now(),
          title: 'Order Cancelled',
          description: 'Cancelled by shopkeeper before morning delivery.',
          isCompleted: true,
        ),
      ],
    );

    final updatedList = List<OrderEntity>.from(state);
    updatedList[index] = updated;
    state = updatedList;
    _persist();

    if (_ref != null) {
      if (target.paymentStatus == PaymentLifecycleStatus.pending) {
        _ref.read(paymentsProvider.notifier).markCancelledForOrder(target.id);
        _ref.read(invoicesProvider.notifier).updateInvoicePaymentStatus(
              target.invoiceNumber ?? target.orderCode,
              PaymentLifecycleStatus.failed,
              reference: 'ORDER-CANCELLED',
            );
      }
      _ref.read(authControllerProvider.notifier).setPendingPaymentBlock(hasPendingPaymentDebt);
      _ref.read(notificationsProvider.notifier).addNotification(
            title: 'Order Cancelled · ${target.orderCode}',
            body: 'Order ${target.orderCode} has been cancelled before dispatch.',
            category: NotificationCategory.ordersAndDelivery,
            relatedOrderCode: target.orderCode,
            actionRoute: '/orders/${target.id}',
            actionLabel: 'View Order',
          );
    }

    return updated;
  }

  /// Updates payment status for an order (e.g. admin manual recording or gateway verification).
  void updatePaymentStatus(String orderId, PaymentLifecycleStatus newStatus) {
    final index = state.indexWhere((o) => o.id == orderId || o.orderCode == orderId);
    if (index < 0) return;
    final target = state[index];
    final updated = target.copyWith(paymentStatus: newStatus);
    final updatedList = List<OrderEntity>.from(state);
    updatedList[index] = updated;
    state = updatedList;
    _persist();
  }

  /// Finds an order by its ID or order code.
  OrderEntity? getOrderById(String orderId) {
    try {
      return state.firstWhere((o) => o.id == orderId || o.orderCode == orderId);
    } catch (_) {
      return null;
    }
  }

  /// Returns true if any active order has an unresolved pending payment.
  bool get hasPendingPaymentDebt {
    return state.any(
      (o) =>
          o.paymentStatus == PaymentLifecycleStatus.pending &&
          o.orderStatus != OrderLifecycleStatus.cancelled,
    );
  }
}

/// Global provider for Orders.
final ordersProvider =
    StateNotifierProvider<OrdersNotifier, List<OrderEntity>>((ref) {
  return OrdersNotifier(ref);
});

/// Coordinated checkout helper creating Order, Payment Transaction, Commercial
/// Non-GST Invoice, and In-App Notification atomically while clearing cart.
OrderEntity? completeMockOrderCheckout(
  WidgetRef ref, {
  required List<CartItemEntity> cartItems,
  required String paymentMethod,
  required String deliveryAddress,
  String? specialInstructions,
  required bool isOnlinePaid,
}) {
  final catalogProducts = ref.read(catalogProvider).products;
  final validItems = cartItems.where((item) {
    if (item.quantity <= 0) return false;
    final match = catalogProducts.cast<ProductEntity?>().firstWhere(
          (p) => p?.id == item.productId,
          orElse: () => null,
        );
    return match == null || match.isAvailable;
  }).toList();

  if (validItems.isEmpty) return null;

  final ordersNotifier = ref.read(ordersProvider.notifier);
  final newOrder = ordersNotifier.createOrder(
    cartItems: validItems,
    paymentMethod: paymentMethod,
    deliveryAddress: deliveryAddress,
    specialInstructions: specialInstructions,
    isOnlinePaid: isOnlinePaid,
  );

  final profile = ref.read(authControllerProvider).profile;
  final cleanNum = newOrder.orderCode.replaceAll(RegExp(r'[^0-9]'), '');
  final paymentRef = isOnlinePaid
      ? 'RZP_PAY_${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}'
      : 'COD-PENDING-$cleanNum';

  ref.read(paymentsProvider.notifier).recordTransaction(
        orderId: newOrder.id,
        orderCode: newOrder.orderCode,
        invoiceNumber: newOrder.invoiceNumber ?? 'INV-$cleanNum',
        amount: newOrder.totalPayable,
        methodType:
            isOnlinePaid ? PaymentMethodType.razorpayUpi : PaymentMethodType.cod,
        status: isOnlinePaid
            ? PaymentLifecycleStatus.paid
            : PaymentLifecycleStatus.pending,
        referenceNumber: paymentRef,
        settlementNote: isOnlinePaid
            ? 'Paid online · Commercial bill ${newOrder.invoiceNumber} issued.'
            : 'Cash payment pending at delivery. New orders are paused until paid.',
      );

  ref.read(invoicesProvider.notifier).createInvoiceFromOrder(
        order: newOrder,
        retailerBusinessName: profile?.businessName ?? 'Om Sai Dairy & Sweets',
        retailerOwnerName: profile?.ownerName ?? 'Ramesh Patil',
        retailerPhone: profile?.phone ?? '+91 98220 12345',
      );

  ref.read(notificationsProvider.notifier).addNotification(
        title: isOnlinePaid
            ? 'Order Confirmed · ${newOrder.orderCode}'
            : 'COD Order Placed · ${newOrder.orderCode}',
        body:
            'Your order for ₹${newOrder.totalPayable.toStringAsFixed(2)} (${validItems.length} items) is scheduled for morning delivery.',
        category: NotificationCategory.ordersAndDelivery,
        relatedOrderCode: newOrder.orderCode,
        relatedInvoiceNumber: newOrder.invoiceNumber,
        actionRoute: '/orders/${newOrder.id}',
        actionLabel: 'View Order',
      );

  if (!isOnlinePaid) {
    ref.read(authControllerProvider.notifier).setPendingPaymentBlock(true);
  }

  ref.read(cartProvider.notifier).clearCart();
  return newOrder;
}
