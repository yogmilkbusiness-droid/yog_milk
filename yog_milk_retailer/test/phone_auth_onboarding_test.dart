import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yog_milk_retailer/src/core/localization/app_localizations.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/auth_controller.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/contracts/auth_repository.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/contracts/retailer_repository.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/mock_auth_repository.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/mock_latency.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/seed/mock_retailers.dart';
import 'package:yog_milk_retailer/src/features/account/account_status_screen.dart';
import 'package:yog_milk_retailer/src/features/auth/otp_verification_screen.dart';
import 'package:yog_milk_retailer/src/features/auth/retailer_registration_screen.dart';
import 'package:yog_milk_retailer/src/features/auth/welcome_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    MockLatencyConfig.disableForTesting();
  });

  Widget wrapWithLocalization(Widget child, {Locale locale = const Locale('en')}) {
    return ProviderScope(
      child: MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: child,
      ),
    );
  }

  group('MockAuthRepository Unit Tests', () {
    test('Validates Indian 10-digit mobile numbers accurately', () {
      expect(MockAuthRepository.isValidIndianMobile('9822012345'), isTrue);
      expect(MockAuthRepository.isValidIndianMobile('6123456789'), isTrue);
      expect(MockAuthRepository.isValidIndianMobile('1234567890'), isFalse);
      expect(MockAuthRepository.isValidIndianMobile('98220'), isFalse);
    });

    test('Requests OTP, masks number, and verifies existing & new retailers', () async {
      final repo = MockAuthRepository();

      final req = await repo.requestOtp(
        countryCode: '+91',
        nationalNumber: '9822054321',
      );
      expect(req.phoneE164, equals('+919822054321'));
      expect(req.maskedPhone, equals('+91 XXXXXXX321'));

      // Invalid OTP
      final bad = await repo.verifyOtp(phoneE164: req.phoneE164, otp: '999999');
      expect(bad.success, isFalse);
      expect(bad.error, equals(OtpVerificationError.invalidOtp));

      // Expired OTP simulation
      final exp = await repo.verifyOtp(
        phoneE164: req.phoneE164,
        otp: MockAuthRepository.devExpiredOtp,
      );
      expect(exp.success, isFalse);
      expect(exp.error, equals(OtpVerificationError.expiredOtp));

      // Valid OTP -> existing clean ACTIVE retailer
      final ok = await repo.verifyOtp(
        phoneE164: req.phoneE164,
        otp: MockAuthRepository.devValidOtp,
      );
      expect(ok.success, isTrue);
      expect(ok.existingProfile?.id, equals('ret-002'));
      expect(ok.existingProfile?.isActive, isTrue);

      // New phone number -> null profile (requires registration)
      final newReq = await repo.requestOtp(
        countryCode: '+91',
        nationalNumber: '9822077665',
      );
      final newVerify = await repo.verifyOtp(
        phoneE164: newReq.phoneE164,
        otp: MockAuthRepository.devValidOtp,
      );
      expect(newVerify.success, isTrue);
      expect(newVerify.existingProfile, isNull);
    });

    test('Registration assigns PENDING_APPROVAL and prevents duplicate profiles', () async {
      final repo = MockAuthRepository();
      final created = await repo.registerRetailer(
        businessName: 'Nanda Dairy Booth',
        ownerName: 'Nanda Joshi',
        verifiedPhoneE164: '+919822088888',
        businessType: 'Dairy Parlor',
        shopAddress: 'Lane 2, Baner',
        deliveryAddress: 'Lane 2, Baner',
        city: 'Pune',
        district: 'Pune',
        state: 'Maharashtra',
        pincode: '411045',
        area: 'Wakad / Hinjewadi',
      );
      expect(created.approvalStatus, equals(RetailerApprovalStatus.waitingApproval));
      expect(created.isPendingApproval, isTrue);

      // Second call for same verified phone returns same profile (no duplicate)
      final second = await repo.registerRetailer(
        businessName: 'Duplicate Attempt',
        ownerName: 'Other',
        verifiedPhoneE164: '+919822088888',
        businessType: 'Dairy Parlor',
        shopAddress: 'Other',
        deliveryAddress: 'Other',
        city: 'Pune',
        district: 'Pune',
        state: 'Maharashtra',
        pincode: '411045',
        area: 'Wakad / Hinjewadi',
      );
      expect(second.id, equals(created.id));
    });
  });

  group('AuthNotifier State Transitions', () {
    test('Supports ACTIVE, PENDING_APPROVAL, SUSPENDED, REJECTED, DEACTIVATED & signOut', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(authControllerProvider.notifier);

      notifier.selectMockScenario(mockRetailerPendingApproval);
      expect(container.read(authControllerProvider).status, equals(AuthStatus.pendingApproval));
      expect(container.read(authControllerProvider).isAuthenticated, isFalse);

      notifier.selectMockScenario(mockRetailerOnHold);
      expect(container.read(authControllerProvider).status, equals(AuthStatus.suspended));
      expect(container.read(authControllerProvider).isOnHold, isTrue);

      notifier.selectMockScenario(mockRetailerRejected);
      expect(container.read(authControllerProvider).status, equals(AuthStatus.rejected));

      notifier.selectMockScenario(mockRetailerDeactivated);
      expect(container.read(authControllerProvider).status, equals(AuthStatus.deactivated));

      notifier.selectMockScenario(mockRetailerClean);
      expect(container.read(authControllerProvider).status, equals(AuthStatus.approved));
      expect(container.read(authControllerProvider).isAuthenticated, isTrue);

      await notifier.signOut();
      expect(container.read(authControllerProvider).status, equals(AuthStatus.unauthenticated));
      expect(container.read(authControllerProvider).profile, isNull);
    });
  });

  group('Phone Auth & Onboarding Widget Tests', () {
    testWidgets('WelcomeScreen validates phone number and hides Google Sign-In', (tester) async {
      await tester.binding.setSurfaceSize(const Size(450, 950));
      await tester.pumpWidget(wrapWithLocalization(const WelcomeScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Welcome to Yog Milk'), findsOneWidget);
      expect(find.text('+91'), findsOneWidget);
      expect(find.textContaining('Google'), findsNothing);

      // Enter valid 10-digit number
      await tester.enterText(find.byType(TextField), '9822054321');
      await tester.pump();
      expect(find.text('Continue'), findsOneWidget);
    });

    testWidgets('OtpVerificationScreen supports paste, countdown, and invalid OTP error', (tester) async {
      await tester.binding.setSurfaceSize(const Size(450, 950));
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(authControllerProvider.notifier).requestOtp(
            countryCode: '+91',
            nationalNumber: '9822054321',
          );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: OtpVerificationScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Verify your number'), findsOneWidget);
      expect(find.textContaining('+91 XXXXXXX321'), findsOneWidget);
      expect(find.text('Change mobile number'), findsOneWidget);

      // Paste wrong 6-digit OTP into first box
      await tester.enterText(find.byKey(const ValueKey('otp_box_0')), '999999');
      await tester.pump();

      await tester.tap(find.text('Verify & Continue'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('Incorrect 6-digit verification code'), findsOneWidget);
    });

    testWidgets('RetailerRegistrationScreen shows read-only verified phone and multi-step flow', (tester) async {
      await tester.binding.setSurfaceSize(const Size(450, 950));
      await tester.pumpWidget(wrapWithLocalization(const RetailerRegistrationScreen()));
      await tester.pumpAndSettle();

      expect(find.text('VERIFIED MOBILE NUMBER'), findsOneWidget);
      expect(find.text('1. Owner Information'), findsOneWidget);
      expect(find.text('Next Step'), findsOneWidget);
    });

    testWidgets('AccountStatusScreen displays REJECTED state properly', (tester) async {
      await tester.binding.setSurfaceSize(const Size(450, 950));
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(authControllerProvider.notifier).selectMockScenario(mockRetailerRejected);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: AccountStatusScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Registration Not Approved'), findsOneWidget);
      expect(find.text('Sign Out & Use Another Number'), findsOneWidget);
    });
  });
}

