import 'package:supabase_flutter/supabase_flutter.dart';
import '../mock_engine/contracts/notification_repository.dart';

class NotificationPageResult {
  final List<NotificationEntity> notifications;
  final bool hasMore;

  const NotificationPageResult({
    required this.notifications,
    required this.hasMore,
  });
}

/// Live Supabase repository for retailer in-app notifications & device tokens.
/// Enforces user scoping via PostgreSQL RLS (`notifications_select_scoped`,
/// `notifications_update_read_own`) and `register_device_token` /
/// `deactivate_device_token` RPCs.
class SupabaseNotificationRepository {
  SupabaseNotificationRepository(this._client);

  final SupabaseClient _client;

  Future<NotificationPageResult> getNotificationsPage({
    String languageCode = 'en',
    NotificationCategory category = NotificationCategory.all,
    int page = 1,
    int pageSize = 30,
  }) async {
    dynamic query = _client.from('notifications').select(
          'id, category, priority, event_type, title_en, title_hi, title_mr, '
          'body_en, body_hi, body_mr, reference_id, action_route, is_read, read_at, created_at',
        );

    if (category == NotificationCategory.ordersAndDelivery) {
      query = query.inFilter('category', ['ORDERS', 'DELIVERIES']);
    } else if (category == NotificationCategory.billing) {
      query = query.eq('category', 'PAYMENTS');
    } else if (category == NotificationCategory.updates) {
      query = query.inFilter('category', ['SYSTEM', 'BROADCASTS']);
    }

    final from = (page - 1) * pageSize;
    final to = from + pageSize; // fetch 1 extra to detect hasMore

    final rows = await query
        .order('created_at', ascending: false)
        .range(from, to) as List<dynamic>;

    final hasMore = rows.length > pageSize;
    final sliced = hasMore ? rows.sublist(0, pageSize) : rows;

    return NotificationPageResult(
      notifications: sliced
          .map(
            (r) => mapNotificationRow(
              r as Map<String, dynamic>,
              languageCode: languageCode,
            ),
          )
          .toList(),
      hasMore: hasMore,
    );
  }

  Future<void> markAsRead(String id) async {
    await _client
        .from('notifications')
        .update({
          'is_read': true,
          'read_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', id);
  }

  Future<void> markAsUnread(String id) async {
    await _client
        .from('notifications')
        .update({
          'is_read': false,
          'read_at': null,
        })
        .eq('id', id);
  }

  Future<void> markAllAsRead() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    await _client
        .from('notifications')
        .update({
          'is_read': true,
          'read_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('recipient_user_id', uid)
        .eq('is_read', false);
  }

  Future<void> registerDeviceToken(String fcmToken) async {
    final clean = fcmToken.trim();
    if (clean.isEmpty) return;
    await _client.rpc(
      'register_device_token',
      params: {
        'p_fcm_token': clean,
        'p_platform': 'ANDROID',
      },
    );
  }

  Future<void> deactivateDeviceToken(String fcmToken) async {
    final clean = fcmToken.trim();
    if (clean.isEmpty) return;
    await _client.rpc(
      'deactivate_device_token',
      params: {'p_fcm_token': clean},
    );
  }

  RealtimeChannel subscribeToNotifications({
    required String userId,
    required void Function() onChanged,
  }) {
    return _client
        .channel('retailer-notifications-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          callback: (_) => onChanged(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'notifications',
          callback: (_) => onChanged(),
        )
        .subscribe();
  }

  static NotificationEntity mapNotificationRow(
    Map<String, dynamic> row, {
    String languageCode = 'en',
  }) {
    final rawCat = ((row['category'] as String?) ?? 'SYSTEM').toUpperCase();
    final mappedCat = switch (rawCat) {
      'ORDERS' || 'DELIVERIES' => NotificationCategory.ordersAndDelivery,
      'PAYMENTS' => NotificationCategory.billing,
      _ => NotificationCategory.updates,
    };

    String pickLocalized(String prefix) {
      final localVal = (row['${prefix}_$languageCode'] as String?)?.trim() ?? '';
      if (localVal.isNotEmpty) return localVal;
      return (row['${prefix}_en'] as String?)?.trim() ?? '';
    }

    final refId = (row['reference_id'] as String?)?.trim();
    final actionRoute = _sanitizeActionRoute(
      row['action_route'] as String?,
      rawCat,
      refId,
    );

    final isOrderRef = refId != null && refId.toUpperCase().startsWith('YM-');
    final isInvoiceRef = refId != null && refId.toUpperCase().startsWith('INV-');

    return NotificationEntity(
      id: (row['id'] as String?) ?? '',
      title: pickLocalized('title'),
      body: pickLocalized('body'),
      timestamp: DateTime.tryParse((row['created_at'] as String?) ?? '') ??
          DateTime.now(),
      category: mappedCat,
      isRead: (row['is_read'] as bool?) ?? false,
      relatedOrderCode: isOrderRef ? refId : null,
      relatedInvoiceNumber: isInvoiceRef ? refId : null,
      actionRoute: actionRoute,
      actionLabel: _actionLabelForRoute(actionRoute),
      rawCategory: rawCat,
      referenceId: refId,
    );
  }

  /// Validates and normalizes deep-link routes to existing GoRouter paths.
  static String _sanitizeActionRoute(
    String? rawRoute,
    String category,
    String? refId,
  ) {
    final route = (rawRoute ?? '').trim();
    if (route.startsWith('/orders/') ||
        route.startsWith('/invoices/') ||
        route == '/orders' ||
        route == '/invoices' ||
        route == '/payments' ||
        route == '/notifications') {
      return route;
    }

    if (refId != null && refId.isNotEmpty) {
      if (refId.toUpperCase().startsWith('INV-')) {
        return '/invoices/$refId';
      }
      if (category == 'DELIVERIES') {
        return '/orders/$refId/tracking';
      }
      if (category == 'ORDERS' || category == 'PAYMENTS') {
        return '/orders/$refId';
      }
    }

    return '/notifications';
  }

  static String? _actionLabelForRoute(String route) {
    if (route.startsWith('/invoices/')) return 'View Invoice';
    if (route.contains('/tracking')) return 'Track Delivery';
    if (route.startsWith('/orders/')) return 'View Order';
    if (route == '/payments') return 'View Payments';
    return null;
  }
}
