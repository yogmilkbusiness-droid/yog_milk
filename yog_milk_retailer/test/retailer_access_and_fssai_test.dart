import 'package:flutter_test/flutter_test.dart';
import 'package:yog_milk_retailer/src/core/auth/supabase_auth_repository.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/auth_controller.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/contracts/retailer_repository.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/mock_auth_repository.dart';

void main() {
  group('Immediate Retailer Access & Optional FSSAI', () {
    test('parseApprovalStatus maps WAITING_APPROVAL to approved and preserves SUSPENDED', () {
      expect(
        SupabaseAuthRepository.parseApprovalStatus('APPROVED'),
        RetailerApprovalStatus.approved,
      );
      expect(
        SupabaseAuthRepository.parseApprovalStatus('WAITING_APPROVAL'),
        RetailerApprovalStatus.approved,
      );
      expect(
        SupabaseAuthRepository.parseApprovalStatus('SUSPENDED'),
        RetailerApprovalStatus.suspended,
      );
      expect(
        SupabaseAuthRepository.parseApprovalStatus('BLOCKED'),
        RetailerApprovalStatus.blocked,
      );
      expect(
        SupabaseAuthRepository.parseApprovalStatus('DEACTIVATED'),
        RetailerApprovalStatus.deactivated,
      );
    });

    test('AuthNotifier registration without FSSAI immediately activates retailer', () async {
      final repo = MockAuthRepository();
      final notifier = AuthNotifier(repo);

      final ok = await notifier.registerRetailer(
        businessName: 'QA Immediate Dairy',
        ownerName: 'QA Owner',
        phone: '+919999888777',
        fssaiNumber: null,
        deliveryAddress: 'Shop 12, Market Yard, Pune',
        city: 'Pune',
        area: 'Market Yard',
      );

      expect(ok, isTrue);
      expect(notifier.state.status, AuthStatus.approved);
      expect(notifier.state.isAuthenticated, isTrue);
      expect(notifier.state.isWaitingApproval, isFalse);
      expect(notifier.state.profile?.fssaiNumber, isNull);
      expect(
        notifier.state.profile?.approvalStatus,
        RetailerApprovalStatus.approved,
      );
    });

    test('AuthNotifier updateFssaiNumber sets and clears optional FSSAI', () async {
      final repo = MockAuthRepository();
      final notifier = AuthNotifier(repo);

      await notifier.registerRetailer(
        businessName: 'QA FSSAI Dairy',
        ownerName: 'QA Owner',
        phone: '+919822099888',
        fssaiNumber: null,
        deliveryAddress: 'Shop 14, Kothrud, Pune',
        city: 'Pune',
        area: 'Kothrud',
      );

      final setOk = await notifier.updateFssaiNumber('11522036000192');
      expect(setOk, isTrue);
      expect(notifier.state.profile?.fssaiNumber, '11522036000192');

      final clearOk = await notifier.updateFssaiNumber('');
      expect(clearOk, isTrue);
      expect(notifier.state.profile?.fssaiNumber, isNull);
    });
  });
}
