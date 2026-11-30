import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yog_milk_retailer/src/core/localization/app_localizations.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/auth_controller.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/mock_latency.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/seed/mock_orders.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/seed/mock_retailers.dart';
import 'package:yog_milk_retailer/src/features/account/account_on_hold_screen.dart';
import 'package:yog_milk_retailer/src/features/account/account_screen.dart';
import 'package:yog_milk_retailer/src/features/account/account_status_screen.dart';
import 'package:yog_milk_retailer/src/features/account/address_management_screen.dart';
import 'package:yog_milk_retailer/src/features/account/business_info_screen.dart';
import 'package:yog_milk_retailer/src/features/auth/approval_pending_screen.dart';
import 'package:yog_milk_retailer/src/features/auth/otp_verification_screen.dart';
import 'package:yog_milk_retailer/src/features/auth/retailer_registration_screen.dart';
import 'package:yog_milk_retailer/src/features/auth/welcome_screen.dart';
import 'package:yog_milk_retailer/src/features/cart/cart_screen.dart';
import 'package:yog_milk_retailer/src/features/catalog/catalog_screen.dart';
import 'package:yog_milk_retailer/src/features/catalog/product_detail_screen.dart';
import 'package:yog_milk_retailer/src/features/checkout/checkout_screen.dart';
import 'package:yog_milk_retailer/src/features/home/home_screen.dart';
import 'package:yog_milk_retailer/src/features/invoices/invoice_detail_screen.dart';
import 'package:yog_milk_retailer/src/features/invoices/invoice_preview_screen.dart';
import 'package:yog_milk_retailer/src/features/invoices/invoices_list_screen.dart';
import 'package:yog_milk_retailer/src/features/notifications/notifications_screen.dart';
import 'package:yog_milk_retailer/src/features/orders/delivery_tracking_screen.dart';
import 'package:yog_milk_retailer/src/features/orders/order_detail_screen.dart';
import 'package:yog_milk_retailer/src/features/orders/orders_list_screen.dart';
import 'package:yog_milk_retailer/src/features/payments/payment_history_screen.dart';
import 'package:yog_milk_retailer/src/features/purchases/purchases_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    MockLatencyConfig.disableForTesting();
  });

  Future<void> pumpSmallPhone(
    WidgetTester tester,
    Widget screen, {
    double textScale = 1.15,
    ProviderContainer? container,
  }) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    final app = MediaQuery(
      data: MediaQueryData(
        size: const Size(360, 740),
        textScaler: TextScaler.linear(textScale),
      ),
      child: MaterialApp(
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: screen,
      ),
    );

    if (container != null) {
      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: app),
      );
    } else {
      await tester.pumpWidget(ProviderScope(child: app));
    }
    await tester.pump(const Duration(milliseconds: 200));
  }

  group('Small Android Phone (360x740 @ 1.15x text) Overflow Audit', () {
    testWidgets('Auth & Onboarding screens render without overflow', (tester) async {
      await pumpSmallPhone(tester, const WelcomeScreen());
      await pumpSmallPhone(tester, const RetailerRegistrationScreen());
      await pumpSmallPhone(tester, const ApprovalPendingScreen());
      await pumpSmallPhone(tester, const AccountOnHoldScreen());

      final c = ProviderContainer();
      addTearDown(c.dispose);
      await c.read(authControllerProvider.notifier).requestOtp(
            countryCode: '+91',
            nationalNumber: '9822054321',
          );
      await pumpSmallPhone(tester, const OtpVerificationScreen(), container: c);

      c.read(authControllerProvider.notifier).selectMockScenario(mockRetailerRejected);
      await pumpSmallPhone(tester, const AccountStatusScreen(), container: c);
    });

    testWidgets('Home, Catalog, Product Detail, Cart, Checkout render without overflow', (tester) async {
      await pumpSmallPhone(tester, const HomeScreen());
      await pumpSmallPhone(tester, const CatalogScreen());
      await pumpSmallPhone(tester, const ProductDetailScreen(productId: 'prod-001'));
      await pumpSmallPhone(tester, const CartScreen());
      await pumpSmallPhone(tester, const CheckoutScreen());
    });

    testWidgets('OrdersList renders without overflow', (tester) async {
      await pumpSmallPhone(tester, const OrdersListScreen());
    });
    testWidgets('OrderDetail renders without overflow', (tester) async {
      await pumpSmallPhone(tester, OrderDetailScreen(orderId: mockActiveOrder.id));
    });
    testWidgets('DeliveryTracking renders without overflow', (tester) async {
      await pumpSmallPhone(tester, DeliveryTrackingScreen(orderId: mockActiveOrder.id));
    });
    testWidgets('PaymentHistory renders without overflow', (tester) async {
      await pumpSmallPhone(tester, const PaymentHistoryScreen());
    });
    testWidgets('InvoicesList renders without overflow', (tester) async {
      await pumpSmallPhone(tester, const InvoicesListScreen());
    });
    testWidgets('InvoiceDetail renders without overflow', (tester) async {
      await pumpSmallPhone(tester, const InvoiceDetailScreen(invoiceId: 'INV-2026-1049'));
    });
    testWidgets('InvoicePreview renders without overflow', (tester) async {
      await pumpSmallPhone(tester, const InvoicePreviewScreen(invoiceId: 'INV-2026-1049'));
    });

    testWidgets('Notifications renders without overflow', (tester) async {
      await pumpSmallPhone(tester, const NotificationsScreen());
    });
    testWidgets('Purchases renders without overflow', (tester) async {
      await pumpSmallPhone(tester, const PurchasesScreen());
    });
    testWidgets('Account renders without overflow', (tester) async {
      await pumpSmallPhone(tester, const AccountScreen());
    });
    testWidgets('Addresses renders without overflow', (tester) async {
      await pumpSmallPhone(tester, const AddressManagementScreen());
    });
    testWidgets('Business Info renders without overflow', (tester) async {
      await pumpSmallPhone(tester, const BusinessInfoScreen());
    });
  });
}
