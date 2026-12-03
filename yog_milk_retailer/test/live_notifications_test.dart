import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/contracts/notification_repository.dart';
import 'package:yog_milk_retailer/src/core/notifications/fcm_service.dart';
import 'package:yog_milk_retailer/src/core/notifications/supabase_notification_repository.dart';
import 'package:yog_milk_retailer/src/features/notifications/notifications_screen.dart';

void main() {
  group('YM-016 Notification Mapper & Deep-Link Tests', () {
    test('mapNotificationRow maps localized titles, categories, and routes', () {
      final row = {
        'id': 'notif-1',
        'category': 'DELIVERIES',
        'priority': 'HIGH',
        'event_type': 'DELIVERY_OUT_FOR_DELIVERY',
        'title_en': 'Out for Delivery',
        'title_hi': 'डिलीवरी के लिए निकला',
        'title_mr': 'डिलिव्हरीसाठी निघाले',
        'body_en': 'Your dawn milk consignment is on the way.',
        'body_hi': 'आपका ऑर्डर रास्ते में है।',
        'body_mr': 'तुमची ऑर्डर येत आहे.',
        'reference_id': 'YM-2026-010005',
        'action_route': null,
        'is_read': false,
        'created_at': '2026-12-02T05:30:00Z',
      };

      final en = SupabaseNotificationRepository.mapNotificationRow(
        row,
        languageCode: 'en',
      );
      final hi = SupabaseNotificationRepository.mapNotificationRow(
        row,
        languageCode: 'hi',
      );
      final mr = SupabaseNotificationRepository.mapNotificationRow(
        row,
        languageCode: 'mr',
      );

      expect(en.title, 'Out for Delivery');
      expect(hi.title, 'डिलीवरी के लिए निकला');
      expect(mr.title, 'डिलिव्हरीसाठी निघाले');
      expect(en.category, NotificationCategory.ordersAndDelivery);
      expect(en.actionRoute, '/orders/YM-2026-010005/tracking');
      expect(en.isRead, isFalse);
      expect(en.relatedOrderCode, 'YM-2026-010005');
    });

    test('FcmService.resolveRouteFromPayload resolves protected routes safely', () {
      expect(
        FcmService.resolveRouteFromPayload({
          'category': 'ORDERS',
          'reference_id': 'YM-2026-010005',
        }),
        '/orders/YM-2026-010005',
      );
      expect(
        FcmService.resolveRouteFromPayload({
          'category': 'DELIVERIES',
          'reference_id': 'YM-2026-010005',
        }),
        '/orders/YM-2026-010005/tracking',
      );
      expect(
        FcmService.resolveRouteFromPayload({
          'category': 'PAYMENTS',
          'reference_id': 'INV-2026-02005',
        }),
        '/invoices/INV-2026-02005',
      );
      expect(
        FcmService.resolveRouteFromPayload({
          'action_route': 'https://evil.example.com',
        }),
        '/notifications',
      );
    });
  });

  group('YM-016 NotificationsScreen Widget Tests', () {
    testWidgets('Renders notification feed, filter chips, and mark all read',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: NotificationsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('Mark all read'), findsOneWidget);

      await tester.tap(find.text('Mark all read'));
      await tester.pumpAndSettle();
      expect(find.text('Mark all read'), findsNothing);
    });
  });
}
