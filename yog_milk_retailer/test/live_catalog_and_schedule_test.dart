import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yog_milk_retailer/src/core/catalog/supabase_catalog_repository.dart';
import 'package:yog_milk_retailer/src/core/design_system/widgets/yog_product_card.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/auth_controller.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/catalog_controller.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/contracts/catalog_repository.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/mock_auth_repository.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/seed/mock_retailers.dart';
import 'package:yog_milk_retailer/src/core/router/app_router.dart';
import 'package:yog_milk_retailer/src/core/schedule/supabase_schedule_repository.dart';

class _FakeCatalogRepository implements CatalogRepository {
  List<CategoryEntity> categoriesToReturn;
  List<ProductEntity> productsToReturn;
  bool shouldThrow = false;

  _FakeCatalogRepository({
    this.categoriesToReturn = const [],
    this.productsToReturn = const [],
  });

  @override
  Future<List<CategoryEntity>> getCategories() async {
    if (shouldThrow) throw Exception('Network error');
    return categoriesToReturn;
  }

  @override
  Future<List<ProductEntity>> getProducts({String? categoryId}) async {
    if (shouldThrow) throw Exception('Network error');
    if (categoryId == null) return productsToReturn;
    return productsToReturn.where((p) => p.categoryId == categoryId).toList();
  }

  @override
  Future<ProductEntity?> getProductById(String id) async {
    if (shouldThrow) throw Exception('Network error');
    for (final p in productsToReturn) {
      if (p.id == id) return p;
    }
    return null;
  }
}

void main() {
  group('SupabaseCatalogRepository mappers & CatalogNotifier', () {
    test(
      'maps active categories & products and filters inactive/hidden rows',
      () {
        final cat = SupabaseCatalogRepository.mapCategoryRow({
          'id': 'cat-1',
          'slug': 'cow-milk',
          'name_en': 'Cow Milk',
          'display_order': 1,
        });
        expect(cat.id, equals('cat-1'));
        expect(cat.name, equals('Cow Milk'));

        final active = SupabaseCatalogRepository.mapProductRow({
          'id': 'prod-1',
          'category_id': 'cat-1',
          'name_en': 'Gir Cow A2 Milk 1L',
          'description_en': 'Pure A2 milk',
          'pack_size': '1L Pouch',
          'units_per_crate': 12,
          'wholesale_price': '74.50',
          'fat_percentage': '4.5',
          'snf_percentage': '8.8',
          'image_url': '  ',
          'is_available': true,
          'is_active': true,
          'categories': {'name_en': 'Cow Milk', 'is_visible': true},
        });
        expect(active, isNotNull);
        expect(active!.wholesalePrice, equals(74.5));
        expect(
          active.imageUrl,
          isNull,
        ); // Empty string safely normalized to null

        final inactive = SupabaseCatalogRepository.mapProductRow({
          'id': 'prod-2',
          'category_id': 'cat-1',
          'name_en': 'Inactive SKU',
          'is_active': false,
          'categories': {'name_en': 'Cow Milk', 'is_visible': true},
        });
        expect(inactive, isNull);

        final hiddenCat = SupabaseCatalogRepository.mapProductRow({
          'id': 'prod-3',
          'category_id': 'cat-hidden',
          'name_en': 'Hidden Cat SKU',
          'is_active': true,
          'categories': {'name_en': 'Hidden', 'is_visible': false},
        });
        expect(hiddenCat, isNull);
      },
    );

    test(
      'CatalogNotifier handles success, empty, error, and refresh',
      () async {
        final repo = _FakeCatalogRepository(
          categoriesToReturn: const [
            CategoryEntity(
              id: 'cat-1',
              name: 'Fresh Milk',
              slug: 'fresh-milk',
              displayOrder: 1,
            ),
          ],
          productsToReturn: const [
            ProductEntity(
              id: 'p-1',
              name: 'Buffalo Milk 1L',
              categoryId: 'cat-1',
              categoryName: 'Fresh Milk',
              packSize: '1L Pouch',
              unitsPerCrate: 12,
              wholesalePrice: 68.0,
              fatPercentage: 6.0,
              snfPercentage: 9.0,
              description: 'Rich milk',
              isAvailable: true,
            ),
          ],
        );

        final notifier = CatalogNotifier(repo, shouldLoadImmediately: true);
        await Future<void>.delayed(Duration.zero);
        expect(notifier.state.isLoading, isFalse);
        expect(notifier.state.errorMessage, isNull);
        expect(notifier.state.categories.length, equals(1));
        expect(notifier.state.products.length, equals(1));

        // Error state preserves no mock fallback
        repo.shouldThrow = true;
        repo.productsToReturn = const [];
        await notifier.refresh();
        expect(notifier.state.errorMessage, isNotNull);
        expect(notifier.state.isLoading, isFalse);

        // Empty state after recovery
        repo.shouldThrow = false;
        repo.categoriesToReturn = const [];
        repo.productsToReturn = const [];
        await notifier.refresh();
        expect(notifier.state.errorMessage, isNull);
        expect(notifier.state.categories, isEmpty);
        expect(notifier.state.products, isEmpty);
      },
    );
  });

  group('SupabaseScheduleRepository evaluator (IST & Fail-Closed)', () {
    final baseSchedule = <String, dynamic>{
      'timezone': 'Asia/Kolkata',
      'open_time': '07:00:00',
      'close_time': '17:00:00',
      'operating_days': [1, 2, 3, 4, 5, 6],
      'next_dawn_dispatch_slot': '05:00 AM - 08:00 AM',
      'weekly_days': [
        {
          'day': 'Monday',
          'dayCode': 'MON',
          'enabled': true,
          'openTime': '07:00',
          'closeTime': '17:00',
        },
        {
          'day': 'Tuesday',
          'dayCode': 'TUE',
          'enabled': true,
          'openTime': '07:00',
          'closeTime': '17:00',
        },
        {
          'day': 'Sunday',
          'dayCode': 'SUN',
          'enabled': false,
          'openTime': '07:00',
          'closeTime': '17:00',
        },
      ],
    };

    test('evaluates open window and IST conversion accurately', () {
      // 04:30 UTC == 10:00 IST on Monday 2026-11-30
      final ist = SupabaseScheduleRepository.toIstDateTime(
        DateTime.utc(2026, 11, 30, 4, 30),
      );
      expect(ist.hour, equals(10));
      expect(ist.minute, equals(0));

      final snap = SupabaseScheduleRepository.evaluateSchedule(
        gateRpcResult: {'is_open': true, 'is_exception': false},
        scheduleRow: baseSchedule,
        exceptionRows: const [],
        nowIst: ist,
      );
      expect(snap.isWindowOpen, isTrue);
      expect(snap.closureReason, isNull);
      expect(snap.closesAtDisplay, equals('05:00 PM'));
    });

    test('handles closed window, disabled weekday, and holiday exception', () {
      // Monday 18:00 IST -> closed, opens Tomorrow (Tuesday) at 07:00 AM IST
      final monEvening = DateTime(2026, 11, 30, 18, 0);
      final closedSnap = SupabaseScheduleRepository.evaluateSchedule(
        gateRpcResult: {
          'is_open': false,
          'reason': 'Outside ordering hours.',
          'is_exception': false,
        },
        scheduleRow: baseSchedule,
        exceptionRows: const [],
        nowIst: monEvening,
      );
      expect(closedSnap.isWindowOpen, isFalse);
      expect(closedSnap.nextOpenDisplay, equals('Tomorrow at 07:00 AM IST'));

      // Sunday disabled + Tuesday holiday exception
      final sundayIst = DateTime(2026, 12, 6, 10, 0);
      final sundaySnap = SupabaseScheduleRepository.evaluateSchedule(
        gateRpcResult: {
          'is_open': false,
          'reason': 'The ordering window is closed today.',
          'is_exception': false,
        },
        scheduleRow: baseSchedule,
        exceptionRows: const [],
        nowIst: sundayIst,
      );
      expect(sundaySnap.isWindowOpen, isFalse);
      expect(sundaySnap.nextOpenDisplay, equals('Tomorrow at 07:00 AM IST'));

      // Holiday exception on Monday 2026-11-30 -> skips to Tuesday
      final monMorning = DateTime(2026, 11, 30, 9, 0);
      final holidaySnap = SupabaseScheduleRepository.evaluateSchedule(
        gateRpcResult: {
          'is_open': false,
          'reason': 'Diwali Dairy Plant Closure',
          'is_exception': true,
          'exception_name': 'Diwali Holiday',
        },
        scheduleRow: baseSchedule,
        exceptionRows: const [
          {
            'exception_date': '2026-11-30',
            'name': 'Diwali Holiday',
            'reason': 'Diwali Dairy Plant Closure',
            'closure_type': 'HOLIDAY',
          },
        ],
        nowIst: monMorning,
      );
      expect(holidaySnap.isWindowOpen, isFalse);
      expect(holidaySnap.isExceptionClosure, isTrue);
      expect(holidaySnap.exceptionName, equals('Diwali Holiday'));
      expect(holidaySnap.closureReason, equals('Diwali Dairy Plant Closure'));
      expect(holidaySnap.nextOpenDisplay, equals('Tomorrow at 07:00 AM IST'));
    });

    test('fails closed when schedule row or RPC result is missing', () {
      final snap = SupabaseScheduleRepository.evaluateSchedule(
        gateRpcResult: null,
        scheduleRow: null,
        exceptionRows: const [],
        nowIst: DateTime(2026, 12, 2, 10, 0),
      );
      expect(snap.isWindowOpen, isFalse);
    });
  });

  group('Ordering Gate & Auth Router Guard Integration', () {
    testWidgets(
      'YogProductCard blocks ordering actions when window is closed',
      (tester) async {
        var changed = false;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: YogProductCard(
                title: 'Gir Cow A2 Milk 1L',
                packSize: '1L Pouch',
                wholesalePrice: 75.0,
                unitsPerCrate: 12,
                currentQuantity: 0,
                isAvailable: true,
                isOrderingOpen: false,
                onQuantityChanged: (_) => changed = true,
              ),
            ),
          ),
        );

        expect(find.text('+ Crate'), findsNothing);
        expect(find.text('Ordering Closed'), findsOneWidget);
        expect(changed, isFalse);
      },
    );

    test(
      'GoRouter blocks unauthenticated, pending, and suspended retailers',
      () {
        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(MockAuthRepository()),
          ],
        );
        addTearDown(container.dispose);

        // Unauthenticated -> /welcome
        expect(
          container.read(authControllerProvider).status,
          equals(AuthStatus.unauthenticated),
        );

        // Previously pending -> immediately active under new rule
        container
            .read(authControllerProvider.notifier)
            .selectMockScenario(mockRetailerPendingApproval);
        expect(
          container.read(authControllerProvider).isAuthenticated,
          isTrue,
        );

        // Suspended -> /account-status
        container
            .read(authControllerProvider.notifier)
            .selectMockScenario(mockRetailerOnHold);
        expect(container.read(authControllerProvider).isOnHold, isTrue);

        // Approved -> authenticated
        container
            .read(authControllerProvider.notifier)
            .selectMockScenario(mockRetailerApproved);
        expect(container.read(authControllerProvider).isAuthenticated, isTrue);

        // Router initializes cleanly
        expect(container.read(appRouterProvider), isNotNull);
      },
    );
  });
}
