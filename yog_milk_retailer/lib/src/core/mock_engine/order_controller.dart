import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import '../orders/supabase_order_repository.dart';
import '../supabase/supabase_config.dart';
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

class OrdersMetaState {
  final bool isLoading;
  final String? errorMessage;
  final bool isLiveBacked;

  const OrdersMetaState({
    this.isLoading = false,
    this.errorMessage,
    this.isLiveBacked = false,
  });
}

final ordersMetaProvider = StateProvider<OrdersMetaState>((ref) {
  return OrdersMetaState(isLiveBacked: SupabaseBootstrap.isInitialized);
});

final orderRepositoryProvider = Provider<SupabaseOrderRepository?>((ref) {
  final client = SupabaseBootstrap.clientOrNull;
  if (client != null) {
    return SupabaseOrderRepository(client);
  }
  return null;
});

/// StateNotifier managing retailer orders (live Supabase when initialized,
/// deterministic mock store in isolated widget tests).
class OrdersNotifier extends StateNotifier<List<OrderEntity>> {
  final Ref? _ref;
  final SupabaseOrderRepository? _repo;
  sb.RealtimeChannel? _ordersChannel;
  String? _subscribedRetailerId;

  OrdersNotifier([this._ref, this._repo])
    : super(
        _repo != null
            ? const []
            : List<OrderEntity>.from(mockInitialOrdersList),
      ) {
    if (_repo != null) {
      final auth = _ref?.read(authControllerProvider);
      if (auth != null && auth.isAuthenticated && auth.profile != null) {
        loadOrders();
        _subscribeRealtime(auth.profile!.id);
      }
    } else {
      _loadSaved();
    }
  }

  bool get isLiveBacked => _repo != null;

  Future<void> _loadSaved() async {
    final saved = await MockStorageService.getOrders();
    if (saved != null && saved.isNotEmpty) {
      state = saved;
    }
  }

  void _persist() {
    if (_repo == null) {
      MockStorageService.saveOrders(state);
    }
  }

  void _subscribeRealtime(String retailerId) {
    final repo = _repo;
    if (repo == null) return;
    if (_subscribedRetailerId == retailerId && _ordersChannel != null) return;

    if (_ordersChannel != null) {
      repo.unsubscribeChannel(_ordersChannel!);
      _ordersChannel = null;
    }
    _subscribedRetailerId = retailerId;
    _ordersChannel = repo.subscribeToRetailerOrders(
      retailerId: retailerId,
      onChanged: () {
        loadOrders();
      },
    );
  }

  Future<void> loadOrders() async {
    final repo = _repo;
    if (repo == null) return;

    _ref?.read(ordersMetaProvider.notifier).state = const OrdersMetaState(
      isLoading: true,
      errorMessage: null,
      isLiveBacked: true,
    );
    try {
      final fetched = await repo.getOrders();
      state = fetched;
      _ref?.read(ordersMetaProvider.notifier).state = const OrdersMetaState(
        isLoading: false,
        errorMessage: null,
        isLiveBacked: true,
      );
    } catch (_) {
      _ref?.read(ordersMetaProvider.notifier).state = const OrdersMetaState(
        isLoading: false,
        errorMessage: 'Unable to load your orders. Please tap Retry.',
        isLiveBacked: true,
      );
    }
  }

  Future<OrderEntity?> fetchOrderById(String idOrCode) async {
    final existing = getOrderById(idOrCode);
    final repo = _repo;
    if (repo == null) return existing;

    try {
      final fetched = await repo.getOrderById(idOrCode);
      if (fetched != null) {
        final idx = state.indexWhere((o) => o.id == fetched.id);
        final updated = List<OrderEntity>.from(state);
        if (idx >= 0) {
          updated[idx] = fetched;
        } else {
          updated.insert(0, fetched);
        }
        state = updated;
      }
      return fetched ?? existing;
    } catch (_) {
      return existing;
    }
  }

  /// Places an atomic, idempotent live order via `place_retailer_order`.
  Future<OrderEntity> placeLiveOrder({
    required List<CartItemEntity> cartItems,
    required String paymentMethod,
    required String idempotencyKey,
    String? addressId,
    String? specialInstructions,
  }) async {
    final repo = _repo;
    if (repo == null) {
      throw StateError('Supabase order repository is not initialized.');
    }

    final created = await repo.placeCartOrder(
      items: cartItems,
      paymentMethod: paymentMethod,
      idempotencyKey: idempotencyKey,
      addressId: addressId,
      specialInstructions: specialInstructions,
    );

    final idx = state.indexWhere((o) => o.id == created.id);
    if (idx >= 0) {
      final updated = List<OrderEntity>.from(state);
      updated[idx] = created;
      state = updated;
    } else {
      state = [created, ...state];
    }

    await _ref?.read(authControllerProvider.notifier).refreshProfileStatus();
    _ref?.read(cartProvider.notifier).clearCart();
    return created;
  }

  /// Mock-only synchronous order creator for isolated widget tests.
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
      specialInstructions:
          specialInstructions ?? 'Insulated drop crate outside store shutter.',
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
      ],
      deliveryHistory: [
        DeliveryStatusHistoryEntry(
          timestamp: now,
          status: DeliveryLifecycleStatus.notAssigned,
          title: 'Not assigned',
          description: 'Order received and queued for driver assignment.',
          isCompleted: true,
        ),
      ],
    );

    state = [newOrder, ...state];
    _persist();
    return newOrder;
  }

  /// Cancels an active order asynchronously (live RPC when Supabase is active;
  /// delegates to synchronous mock cancellation in tests).
  Future<OrderEntity?> cancelOrderAsync(
    String orderId, {
    String reason = 'Cancelled by shopkeeper before morning delivery.',
  }) async {
    final repo = _repo;
    if (repo != null) {
      await repo.cancelOrder(orderId, reason: reason);
      await loadOrders();
      await _ref?.read(authControllerProvider.notifier).refreshProfileStatus();
      return getOrderById(orderId);
    }
    return cancelOrder(orderId, reason: reason);
  }

  /// Synchronous mock cancellation preserved for existing unit/widget tests.
  OrderEntity? cancelOrder(
    String orderId, {
    String reason = 'Cancelled by shopkeeper before morning delivery.',
  }) {
    final index = state.indexWhere(
      (o) => o.id == orderId || o.orderCode == orderId,
    );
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
          description: reason,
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
        _ref
            .read(invoicesProvider.notifier)
            .updateInvoicePaymentStatus(
              target.invoiceNumber ?? target.orderCode,
              PaymentLifecycleStatus.failed,
              reference: 'ORDER-CANCELLED',
            );
      }
      _ref
          .read(authControllerProvider.notifier)
          .setPendingPaymentBlock(hasPendingPaymentDebt);
      _ref
          .read(notificationsProvider.notifier)
          .addNotification(
            title: 'Order Cancelled · ${target.orderCode}',
            body:
                'Order ${target.orderCode} has been cancelled before dispatch.',
            category: NotificationCategory.ordersAndDelivery,
            relatedOrderCode: target.orderCode,
            actionRoute: '/orders/${target.id}',
            actionLabel: 'View Order',
          );
    }

    return updated;
  }

  void updatePaymentStatus(String orderId, PaymentLifecycleStatus newStatus) {
    if (_repo != null) return;
    final index = state.indexWhere(
      (o) => o.id == orderId || o.orderCode == orderId,
    );
    if (index < 0) return;
    final target = state[index];
    final updated = target.copyWith(paymentStatus: newStatus);
    final updatedList = List<OrderEntity>.from(state);
    updatedList[index] = updated;
    state = updatedList;
    _persist();
  }

  OrderEntity? getOrderById(String orderId) {
    try {
      return state.firstWhere((o) => o.id == orderId || o.orderCode == orderId);
    } catch (_) {
      return null;
    }
  }

  bool get hasPendingPaymentDebt {
    return state.any(
      (o) =>
          o.paymentStatus == PaymentLifecycleStatus.pending &&
          o.orderStatus != OrderLifecycleStatus.cancelled,
    );
  }

  @override
  void dispose() {
    if (_ordersChannel != null && _repo != null) {
      _repo.unsubscribeChannel(_ordersChannel!);
    }
    super.dispose();
  }
}

/// Global provider for Orders.
final ordersProvider = StateNotifierProvider<OrdersNotifier, List<OrderEntity>>(
  (ref) {
    final repo = ref.watch(orderRepositoryProvider);
    ref.watch(authControllerProvider.select((a) => a.isAuthenticated));
    return OrdersNotifier(ref, repo);
  },
);

/// Mock checkout helper preserved for isolated mock widget tests.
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

  ref
      .read(paymentsProvider.notifier)
      .recordTransaction(
        orderId: newOrder.id,
        orderCode: newOrder.orderCode,
        invoiceNumber: newOrder.invoiceNumber ?? 'INV-$cleanNum',
        amount: newOrder.totalPayable,
        methodType: isOnlinePaid
            ? PaymentMethodType.razorpayUpi
            : PaymentMethodType.cod,
        status: isOnlinePaid
            ? PaymentLifecycleStatus.paid
            : PaymentLifecycleStatus.pending,
        referenceNumber: paymentRef,
        settlementNote: isOnlinePaid
            ? 'Paid online · Commercial bill ${newOrder.invoiceNumber} issued.'
            : 'Cash payment pending at delivery. New orders are paused until paid.',
      );

  ref
      .read(invoicesProvider.notifier)
      .createInvoiceFromOrder(
        order: newOrder,
        retailerBusinessName: profile?.businessName ?? 'Om Sai Dairy & Sweets',
        retailerOwnerName: profile?.ownerName ?? 'Ramesh Patil',
        retailerPhone: profile?.phone ?? '+91 98220 12345',
      );

  ref
      .read(notificationsProvider.notifier)
      .addNotification(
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
