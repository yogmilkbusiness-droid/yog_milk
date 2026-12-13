import 'package:flutter_test/flutter_test.dart';
import 'package:yog_milk_retailer/src/core/addresses/supabase_address_repository.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/address_controller.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/contracts/address_repository.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/contracts/order_repository.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/contracts/payment_repository.dart';
import 'package:yog_milk_retailer/src/core/payments/supabase_payment_repository.dart';
import 'package:yog_milk_retailer/src/core/supabase/supabase_config.dart';

void main() {
  group('Phase 1 Live Integration Guards & Mappers', () {
    test('SupabaseBootstrap.isInitialized is false in unit tests without dart-define', () {
      expect(SupabaseBootstrap.isInitialized, isFalse);
      expect(SupabaseBootstrap.clientOrNull, isNull);
    });

    test('AddressNotifier in offline test mode handles default switching safely', () {
      final notifier = AddressNotifier();
      notifier.addAddress(
        const DeliveryAddressEntity(
          id: 'qa-addr-1',
          title: 'QA Branch',
          businessName: 'QA Dairy',
          street: 'Lane 5',
          area: 'Kothrud',
          city: 'Pune',
          pincode: '411038',
          isDefault: true,
        ),
      );
      expect(notifier.defaultAddress?.id, 'qa-addr-1');
      expect(notifier.state.where((a) => a.isDefault).length, 1);
    });

    test('SupabaseAddressRepository and SupabasePaymentRepository are loadable', () {
      expect(SupabaseAddressRepository, isNotNull);
      expect(SupabasePaymentRepository, isNotNull);
      expect(PaymentMethodType.cod.shortLabel, 'COD');
      expect(PaymentLifecycleStatus.refunded.name, 'refunded');
    });
  });
}
