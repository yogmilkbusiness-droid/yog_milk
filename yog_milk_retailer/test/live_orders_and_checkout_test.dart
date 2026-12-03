import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yog_milk_retailer/src/core/localization/app_localizations.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/cart_controller.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/catalog_controller.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/contracts/catalog_repository.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/contracts/order_repository.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/order_controller.dart';
import 'package:yog_milk_retailer/src/core/orders/supabase_order_repository.dart';
import 'package:yog_milk_retailer/src/features/cart/cart_screen.dart';
import 'package:yog_milk_retailer/src/features/orders/delivery_tracking_screen.dart';

void main() {
  group('SupabaseOrderRepository mappers & idempotency', () {
    test('generates unique UUIDv4 idempotency keys', () {
      final k1 = SupabaseOrderRepository.generateIdempotencyKey();
      final k2 = SupabaseOrderRepository.generateIdempotencyKey();
      expect(k1, isNot(equals(k2)));
      expect(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ).hasMatch(k1),
        isTrue,
      );
    });

    test('maps historical order snapshot, items, and status timeline', () {
      final order = SupabaseOrderRepository.mapOrderRow({
        'id': 'ord-uuid-1',
        'order_code': 'YM-2026-000123',
        'order_status': 'CONFIRMED',
        'payment_status': 'PENDING',
        'delivery_status': 'NOT_ASSIGNED',
        'payment_method': 'COD',
        'subtotal': '840.00',
        'delivery_charge': '50.00',
        'total_payable': '890.00',
        'delivery_address': 'Shop 4, Kothrud, Pune',
        'special_instructions': 'Ring bell',
        'placed_at': '2026-12-02T04:00:00Z',
        'order_items': [
          {
            'product_id': 'prod-1',
            'product_name_snapshot': 'Gir Cow A2 Milk 1L',
            'pack_size_snapshot': '1L Pouch',
            'quantity': 12,
            'crate_count': 1,
            'unit_price_snapshot': '70.00',
            'line_total': '840.00',
          },
        ],
        'order_status_history': [
          {
            'status_type': 'ORDER',
            'from_status': null,
            'to_status': 'PLACED',
            'title': 'Order Placed',
            'description': 'Order YM-2026-000123 placed via COD.',
            'actor_name': 'Ramesh Patil',
            'created_at': '2026-12-02T04:00:00Z',
          },
          {
            'status_type': 'ORDER',
            'from_status': 'PLACED',
            'to_status': 'CONFIRMED',
            'title': 'Order CONFIRMED',
            'description': 'Confirmed by Dispatch',
            'actor_name': 'Admin Staff',
            'created_at': '2026-12-02T04:10:00Z',
          },
        ],
        'deliveries': {'delivery_code': 'YMD-2026-000123'},
        'invoices': {'invoice_number': 'INV-2026-00123'},
      });

      expect(order.orderCode, equals('YM-2026-000123'));
      expect(order.orderStatus, equals(OrderLifecycleStatus.confirmed));
      expect(order.paymentStatus, equals(PaymentLifecycleStatus.pending));
      expect(order.deliveryStatus, equals(DeliveryLifecycleStatus.notAssigned));
      expect(order.items.single.unitPrice, equals(70.0));
      expect(order.items.single.lineTotal, equals(840.0));
      expect(order.totalPayable, equals(890.0));
      expect(order.statusHistory.length, equals(2));
      expect(order.deliveryReference, equals('YMD-2026-000123'));
      expect(order.invoiceNumber, equals('INV-2026-00123'));
    });
  });

  group('CartNotifier live validation & reorder', () {
    test(
      'flags unavailable items without silently deleting them and updates prices',
      () {
        const activeProd = ProductEntity(
          id: 'p-1',
          name: 'Buffalo Milk 1L',
          categoryId: 'c-1',
          categoryName: 'Milk',
          packSize: '1L',
          unitsPerCrate: 12,
          wholesalePrice: 72.0,
          fatPercentage: 6.0,
          snfPercentage: 9.0,
          description: 'Fresh',
          isAvailable: true,
        );
        const staleProd = ProductEntity(
          id: 'p-2',
          name: 'Paused Paneer 1kg',
          categoryId: 'c-1',
          categoryName: 'Paneer',
          packSize: '1kg',
          unitsPerCrate: 10,
          wholesalePrice: 320.0,
          fatPercentage: 22.0,
          snfPercentage: 10.0,
          description: 'Paused',
          isAvailable: true,
        );

        final cart = CartNotifier(isLiveMode: true);
        cart.setQuantity(activeProd, 12);
        cart.setQuantity(staleProd, 10);

        final updatedCatalog = [
          const ProductEntity(
            id: 'p-1',
            name: 'Buffalo Milk 1L',
            categoryId: 'c-1',
            categoryName: 'Milk',
            packSize: '1L',
            unitsPerCrate: 12,
            wholesalePrice: 75.0, // Price updated
            fatPercentage: 6.0,
            snfPercentage: 9.0,
            description: 'Fresh',
            isAvailable: true,
          ),
          const ProductEntity(
            id: 'p-2',
            name: 'Paused Paneer 1kg',
            categoryId: 'c-1',
            categoryName: 'Paneer',
            packSize: '1kg',
            unitsPerCrate: 10,
            wholesalePrice: 320.0,
            fatPercentage: 22.0,
            snfPercentage: 10.0,
            description: 'Paused',
            isAvailable: false, // Now unavailable
          ),
        ];

        final validation = cart.validateAgainstCatalog(updatedCatalog);
        expect(validation.hasUnavailableItems, isTrue);
        expect(validation.unavailableProductIds, equals(['p-2']));
        expect(validation.priceUpdatedNames, equals(['Buffalo Milk 1L']));
        // Item p-2 was NOT silently deleted
        expect(cart.state.items.length, equals(2));
        expect(cart.state.findItem('p-1')?.unitPrice, equals(75.0));
      },
    );

    testWidgets(
      'CartScreen displays warning when item is unavailable in catalog',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(450, 950));
        final cart = CartNotifier(isLiveMode: true);
        cart.setQuantity(
          const ProductEntity(
            id: 'missing-prod',
            name: 'Discontinued Ghee',
            categoryId: 'c-1',
            categoryName: 'Ghee',
            packSize: '500ml',
            unitsPerCrate: 6,
            wholesalePrice: 500.0,
            fatPercentage: 99.0,
            snfPercentage: 0.0,
            description: 'Ghee',
            isAvailable: true,
          ),
          6,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              cartProvider.overrideWith((_) => cart),
              catalogProvider.overrideWith((_) => CatalogNotifier(null)),
            ],
            child: const MaterialApp(
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: CartScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Unavailable Items in Basket'), findsOneWidget);
        expect(find.textContaining('Discontinued Ghee'), findsWidgets);
      },
    );
  });

  group('Delivery Tracking & delivery_status_history', () {
    test('maps deliveries.delivery_status_history cleanly', () {
      final order = SupabaseOrderRepository.mapOrderRow({
        'id': 'ord-uuid-2',
        'order_code': 'YM-2026-000124',
        'order_status': 'OUT_FOR_DELIVERY',
        'payment_status': 'PENDING',
        'delivery_status': 'OUT_FOR_DELIVERY',
        'payment_method': 'COD',
        'subtotal': '500.00',
        'delivery_charge': '50.00',
        'total_payable': '550.00',
        'delivery_address': 'Shop 9, Hadapsar, Pune',
        'placed_at': '2026-12-02T04:00:00Z',
        'order_items': const [],
        'order_status_history': const [],
        'deliveries': {
          'delivery_code': 'YMD-2026-000124',
          'driver_name': 'Raju Shinde',
          'driver_phone': '+91 98230 00001',
          'delivery_status_history': [
            {
              'to_status': 'ASSIGNED',
              'title': 'Assigned',
              'description': 'Delivery driver assigned.',
              'note': 'Van 1',
              'created_at': '2026-12-02T04:15:00Z',
            },
            {
              'to_status': 'OUT_FOR_DELIVERY',
              'title': 'Delivery OUT_FOR_DELIVERY',
              'description': 'Out for delivery.',
              'note': null,
              'created_at': '2026-12-02T05:00:00Z',
            },
          ],
        },
        'invoices': {'invoice_number': 'INV-2026-00124'},
      });

      expect(order.driverName, equals('Raju Shinde'));
      expect(order.deliveryHistory.length, equals(2));
      expect(
        order.deliveryHistory.last.status,
        equals(DeliveryLifecycleStatus.outForDelivery),
      );
    });

    testWidgets(
      'DeliveryTrackingScreen renders failed delivery alert cleanly',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(450, 950));
        final failedOrder = OrderEntity(
          id: 'ord-fail-1',
          orderCode: 'YM-2026-000999',
          orderDate: DateTime(2026, 12, 2, 5),
          orderStatus: OrderLifecycleStatus.deliveryFailed,
          paymentStatus: PaymentLifecycleStatus.pending,
          deliveryStatus: DeliveryLifecycleStatus.failed,
          paymentMethod: 'COD',
          items: const [],
          subtotal: 500.0,
          deliveryCharge: 50.0,
          totalPayable: 550.0,
          deliveryAddress: 'Shop 9, Hadapsar, Pune',
          deliveryReference: 'YMD-2026-000999',
          driverName: 'Raju Shinde',
          driverPhone: '+91 98230 00001',
        );

        final ordersNotifier = OrdersNotifier(null);
        ordersNotifier.state = [failedOrder];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [ordersProvider.overrideWith((_) => ordersNotifier)],
            child: const MaterialApp(
              home: DeliveryTrackingScreen(orderId: 'ord-fail-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Order YM-2026-000999'), findsOneWidget);
        expect(find.text('Raju Shinde'), findsOneWidget);
      },
    );
  });
}
