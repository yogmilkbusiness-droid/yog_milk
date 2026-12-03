import 'dart:math';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../mock_engine/cart_controller.dart';
import '../mock_engine/contracts/order_repository.dart';

/// Live Supabase repository for retailer cart checkout, order history,
/// order details, cancellation, and Realtime order status updates.
class SupabaseOrderRepository implements OrderRepository {
  SupabaseOrderRepository(this._client);

  final SupabaseClient _client;

  static const String _orderSelect = '''
    id, order_code, order_status, payment_status, delivery_status,
    payment_method, subtotal, delivery_charge, total_payable,
    delivery_address, scheduled_slot, special_instructions, placed_at,
    order_items(
      product_id, product_name_snapshot, pack_size_snapshot,
      quantity, crate_count, unit_price_snapshot, line_total
    ),
    order_status_history(
      status_type, from_status, to_status, title, description, actor_name, created_at
    ),
    deliveries(
      delivery_code, driver_name, driver_phone, common_van_info,
      failure_reason, follow_up_action, dispatch_notes,
      delivery_status_history(
        to_status, title, description, note, actor_name, created_at
      )
    ),
    invoices(
      invoice_number
    )
  ''';

  @override
  Future<List<OrderEntity>> getOrders() async {
    final rows = await _client
        .from('orders')
        .select(_orderSelect)
        .order('placed_at', ascending: false);

    return (rows as List<dynamic>)
        .map((r) => mapOrderRow(r as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<OrderEntity?> getOrderById(String id) async {
    final isUuid = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
      caseSensitive: false,
    ).hasMatch(id);

    final row = await _client
        .from('orders')
        .select(_orderSelect)
        .eq(isUuid ? 'id' : 'order_code', id)
        .maybeSingle();

    if (row == null) return null;
    return mapOrderRow(row);
  }

  @override
  Future<OrderEntity?> getPendingPaymentOrder() async {
    final row = await _client
        .from('orders')
        .select(_orderSelect)
        .inFilter('payment_status', ['PENDING', 'PARTIALLY_PAID'])
        .neq('order_status', 'CANCELLED')
        .order('placed_at', ascending: false)
        .limit(1)
        .maybeSingle();

    if (row == null) return null;
    return mapOrderRow(row);
  }

  @override
  Future<bool> hasPendingPaymentBlock() async {
    final pending = await getPendingPaymentOrder();
    return pending != null;
  }

  /// Places an atomic, server-priced, idempotent order via `place_retailer_order`.
  Future<OrderEntity> placeCartOrder({
    required List<CartItemEntity> items,
    required String paymentMethod,
    required String idempotencyKey,
    String? addressId,
    String? specialInstructions,
  }) async {
    final payloadItems = items
        .map(
          (item) => {'product_id': item.productId, 'quantity': item.quantity},
        )
        .toList();

    final cleanNotes = specialInstructions?.trim();
    final res = await _client.rpc(
      'place_retailer_order',
      params: {
        'p_items': payloadItems,
        'p_payment_method': paymentMethod,
        'p_address_id': addressId,
        'p_special_instructions': (cleanNotes != null && cleanNotes.isNotEmpty)
            ? cleanNotes
            : null,
        'p_idempotency_key': idempotencyKey,
      },
    );

    final map = res is Map<String, dynamic>
        ? res
        : Map<String, dynamic>.from(res as Map);
    final orderId = map['order_id'] as String?;
    if (orderId == null || orderId.isEmpty) {
      throw StateError('Order placement did not return a valid order_id.');
    }

    final created = await getOrderById(orderId);
    if (created == null) {
      throw StateError('Order $orderId was created but could not be loaded.');
    }
    return created;
  }

  @override
  Future<OrderEntity> placeOrder({
    required List<OrderItemEntity> items,
    required String paymentMethod,
    required String deliveryAddress,
    String? specialInstructions,
  }) async {
    final cartItems = items
        .map(
          (i) => CartItemEntity(
            productId: i.productId,
            productName: i.productName,
            packSize: i.packSize,
            unitsPerCrate: 1,
            unitPrice: i.unitPrice,
            quantity: i.quantity,
          ),
        )
        .toList();

    return placeCartOrder(
      items: cartItems,
      paymentMethod: paymentMethod,
      idempotencyKey: generateIdempotencyKey(),
      specialInstructions: specialInstructions,
    );
  }

  @override
  Future<OrderEntity> cancelOrder(
    String orderId, {
    String reason = 'Cancelled by retailer',
  }) async {
    await _client.rpc(
      'cancel_order_atomic',
      params: {
        'p_order_id': orderId,
        'p_reason': reason.trim().isEmpty
            ? 'Cancelled by retailer'
            : reason.trim(),
      },
    );
    final updated = await getOrderById(orderId);
    if (updated == null) {
      throw StateError(
        'Order $orderId could not be reloaded after cancellation.',
      );
    }
    return updated;
  }

  RealtimeChannel subscribeToRetailerOrders({
    required String retailerId,
    required void Function() onChanged,
  }) {
    final channel = _client.channel('retailer-orders-$retailerId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'orders',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'retailer_id',
            value: retailerId,
          ),
          callback: (_) => onChanged(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'deliveries',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'retailer_id',
            value: retailerId,
          ),
          callback: (_) => onChanged(),
        );
    channel.subscribe();
    return channel;
  }

  void unsubscribeChannel(RealtimeChannel channel) {
    _client.removeChannel(channel);
  }

  static String generateIdempotencyKey() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20, 32)}';
  }

  static OrderEntity mapOrderRow(Map<String, dynamic> row) {
    final rawItems = (row['order_items'] as List<dynamic>?) ?? const [];
    final items = rawItems.map((raw) {
      final m = raw as Map<String, dynamic>;
      return OrderItemEntity(
        productId: (m['product_id'] as String?) ?? '',
        productName: (m['product_name_snapshot'] as String?) ?? '',
        packSize: (m['pack_size_snapshot'] as String?) ?? '',
        quantity: _parseInt(m['quantity']),
        crateCount: _parseInt(m['crate_count'], fallback: 1),
        unitPrice: _parseDouble(m['unit_price_snapshot']),
        lineTotal: _parseDouble(m['line_total']),
      );
    }).toList();

    final rawHistory =
        (row['order_status_history'] as List<dynamic>?) ?? const [];
    final statusHistory = <OrderStatusHistoryEntry>[];
    final deliveryHistory = <DeliveryStatusHistoryEntry>[];

    final sortedHistory =
        rawHistory.map((e) => e as Map<String, dynamic>).toList()..sort(
          (a, b) => ((a['created_at'] as String?) ?? '').compareTo(
            (b['created_at'] as String?) ?? '',
          ),
        );

    for (final h in sortedHistory) {
      final type = (h['status_type'] as String?) ?? 'ORDER';
      final ts =
          DateTime.tryParse((h['created_at'] as String?) ?? '') ??
          DateTime.now();
      final title =
          (h['title'] as String?) ?? (h['to_status'] as String?) ?? '';
      final desc = (h['description'] as String?) ?? '';
      final actor = (h['actor_name'] as String?) ?? 'System';

      if (type == 'DELIVERY') {
        deliveryHistory.add(
          DeliveryStatusHistoryEntry(
            timestamp: ts,
            status: parseDeliveryStatus(h['to_status'] as String?),
            title: title,
            description: desc,
            note: 'Updated by $actor',
            isCompleted: true,
          ),
        );
      } else if (type == 'ORDER') {
        statusHistory.add(
          OrderStatusHistoryEntry(
            timestamp: ts,
            title: title,
            description: desc,
            isCompleted: true,
          ),
        );
      }
    }

    final delivery = _firstMap(row['deliveries']);
    final invoice = _firstMap(row['invoices']);

    // Prefer detailed delivery_status_history when present; fall back to
    // order_status_history DELIVERY entries if empty.
    final rawDelivHist =
        (delivery?['delivery_status_history'] as List<dynamic>?) ?? const [];
    if (rawDelivHist.isNotEmpty) {
      deliveryHistory.clear();
      final sortedDeliv =
          rawDelivHist.map((e) => e as Map<String, dynamic>).toList()..sort(
            (a, b) => ((a['created_at'] as String?) ?? '').compareTo(
              (b['created_at'] as String?) ?? '',
            ),
          );
      for (final dh in sortedDeliv) {
        final ts =
            DateTime.tryParse((dh['created_at'] as String?) ?? '') ??
            DateTime.now();
        deliveryHistory.add(
          DeliveryStatusHistoryEntry(
            timestamp: ts,
            status: parseDeliveryStatus(dh['to_status'] as String?),
            title: (dh['title'] as String?) ?? '',
            description: (dh['description'] as String?) ?? '',
            note: dh['note'] as String?,
            isCompleted: true,
          ),
        );
      }
    }

    return OrderEntity(
      id: row['id'] as String,
      orderCode: (row['order_code'] as String?) ?? '',
      orderDate:
          DateTime.tryParse((row['placed_at'] as String?) ?? '') ??
          DateTime.now(),
      orderStatus: parseOrderStatus(row['order_status'] as String?),
      paymentStatus: parsePaymentStatus(row['payment_status'] as String?),
      deliveryStatus: parseDeliveryStatus(row['delivery_status'] as String?),
      paymentMethod: (row['payment_method'] as String?) ?? 'COD',
      items: items,
      subtotal: _parseDouble(row['subtotal']),
      deliveryCharge: _parseDouble(row['delivery_charge']),
      totalPayable: _parseDouble(row['total_payable']),
      deliveryAddress: (row['delivery_address'] as String?) ?? '',
      deliveryReference:
          (delivery?['delivery_code'] as String?) ?? 'Pending Assignment',
      driverName: delivery?['driver_name'] as String?,
      driverPhone: delivery?['driver_phone'] as String?,
      specialInstructions: row['special_instructions'] as String?,
      invoiceNumber: invoice?['invoice_number'] as String?,
      statusHistory: statusHistory,
      deliveryHistory: deliveryHistory,
    );
  }

  static Map<String, dynamic>? _firstMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is List && raw.isNotEmpty && raw.first is Map<String, dynamic>) {
      return raw.first as Map<String, dynamic>;
    }
    return null;
  }

  static OrderLifecycleStatus parseOrderStatus(String? raw) {
    switch ((raw ?? '').toUpperCase()) {
      case 'PLACED':
        return OrderLifecycleStatus.placed;
      case 'CONFIRMED':
        return OrderLifecycleStatus.confirmed;
      case 'PROCESSING':
        return OrderLifecycleStatus.processing;
      case 'READY_FOR_DELIVERY':
        return OrderLifecycleStatus.readyForDelivery;
      case 'OUT_FOR_DELIVERY':
        return OrderLifecycleStatus.outForDelivery;
      case 'DELIVERED':
        return OrderLifecycleStatus.delivered;
      case 'CANCELLED':
        return OrderLifecycleStatus.cancelled;
      case 'DELIVERY_FAILED':
        return OrderLifecycleStatus.deliveryFailed;
      default:
        return OrderLifecycleStatus.placed;
    }
  }

  static PaymentLifecycleStatus parsePaymentStatus(String? raw) {
    switch ((raw ?? '').toUpperCase()) {
      case 'PENDING':
        return PaymentLifecycleStatus.pending;
      case 'PROCESSING':
        return PaymentLifecycleStatus.processing;
      case 'PAID':
        return PaymentLifecycleStatus.paid;
      case 'FAILED':
        return PaymentLifecycleStatus.failed;
      case 'REFUNDED':
        return PaymentLifecycleStatus.refunded;
      case 'PARTIALLY_PAID':
      case 'PARTIALLY_REFUNDED':
        return PaymentLifecycleStatus.partiallyRefunded;
      default:
        return PaymentLifecycleStatus.pending;
    }
  }

  static DeliveryLifecycleStatus parseDeliveryStatus(String? raw) {
    switch ((raw ?? '').toUpperCase()) {
      case 'NOT_ASSIGNED':
        return DeliveryLifecycleStatus.notAssigned;
      case 'ASSIGNED':
        return DeliveryLifecycleStatus.assigned;
      case 'PICKED_UP':
        return DeliveryLifecycleStatus.pickedUp;
      case 'OUT_FOR_DELIVERY':
        return DeliveryLifecycleStatus.outForDelivery;
      case 'DELIVERED':
        return DeliveryLifecycleStatus.delivered;
      case 'DELIVERY_FAILED':
      case 'RETURNED':
        return DeliveryLifecycleStatus.failed;
      default:
        return DeliveryLifecycleStatus.notAssigned;
    }
  }

  static int _parseInt(dynamic val, {int fallback = 0}) {
    if (val is int) return val;
    if (val is num) return val.toInt();
    return int.tryParse(val?.toString() ?? '') ?? fallback;
  }

  static double _parseDouble(dynamic val, {double fallback = 0.0}) {
    if (val is double) return val;
    if (val is num) return val.toDouble();
    return double.tryParse(val?.toString() ?? '') ?? fallback;
  }
}
