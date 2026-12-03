import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yog_milk_retailer/src/core/invoices/invoice_pdf_builder.dart';
import 'package:yog_milk_retailer/src/core/invoices/supabase_invoice_repository.dart';
import 'package:yog_milk_retailer/src/core/localization/app_localizations.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/contracts/invoice_repository.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/contracts/order_repository.dart';
import 'package:yog_milk_retailer/src/features/invoices/invoice_detail_screen.dart';
import 'package:yog_milk_retailer/src/features/invoices/invoices_list_screen.dart';

void main() {
  group('YM-015 SupabaseInvoiceRepository & Non-GST PDF Tests', () {
    test('mapInvoiceRow preserves historical snapshots & cleans placeholders', () {
      final inv = SupabaseInvoiceRepository.mapInvoiceRow({
        'id': 'inv-uuid-1',
        'invoice_number': 'INV-2026-02005',
        'order_id': 'ord-uuid-1',
        'retailer_id': 'ret-uuid-1',
        'invoice_date': '2026-12-01',
        'supplier_snapshot': {
          'firm_name': 'YOG MILK',
          'legal_entity_name': 'Yog Milk Agro',
          'address': 'PENDING_CONFIGURATION',
          'fssai': 'PENDING_CONFIGURATION',
          'phone': 'PENDING_CONFIGURATION',
        },
        'retailer_snapshot': {
          'business_name': 'Om Sai Dairy',
          'owner_name': 'Suresh Patil',
          'address': 'Shop 4, Kothrud',
          'phone': '+919876543210',
        },
        'subtotal': '1000.00',
        'delivery_fee': '50.00',
        'total_payable': '1050.00',
        'amount_received': '400.00',
        'balance_due': '650.00',
        'status': 'ISSUED',
        'is_gst_exempt': true,
        'pdf_storage_path': 'ret-uuid-1/INV-2026-02005.pdf',
        'orders': {
          'order_code': 'YM-2026-010005',
          'payment_method': 'COD',
          'payment_status': 'PARTIALLY_PAID',
          'deliveries': {'delivery_code': 'YMD-2026-010005'},
        },
        'invoice_items': [
          {
            'product_id': 'prod-1',
            'product_name': 'A2 Gir Cow Milk (Historical)',
            'pack_size': '1L',
            'quantity': 10,
            'crate_count': 1,
            'unit_price': '100.00',
            'line_total': '1000.00',
          },
        ],
      });

      expect(inv.invoiceNumber, 'INV-2026-02005');
      expect(inv.orderCode, 'YM-2026-010005');
      expect(inv.supplierBusinessName, 'Yog Milk Agro');
      expect(inv.supplierAddress, '');
      expect(inv.supplierFssaiNumber, '');
      expect(inv.totalAmount, 1050.0);
      expect(inv.amountReceived, 400.0);
      expect(inv.amountDue, 650.0);
      expect(inv.hasArchivedPdf, isTrue);
      expect(inv.isGstExempt, isTrue);
      expect(inv.items.length, 1);
      expect(inv.items.first.productName, 'A2 Gir Cow Milk (Historical)');
    });

    test('InvoicePdfBuilder produces valid %PDF- bytes without GST', () async {
      final entity = CommercialInvoiceEntity(
        id: 'inv-1',
        invoiceNumber: 'INV-2026-02099',
        orderCode: 'YM-2026-010099',
        deliveryReference: 'YMD-2026-010099',
        invoiceDate: DateTime(2026, 12, 2),
        retailerBusinessName: 'Shree Krishna Milk Centre',
        retailerOwnerName: 'Ramesh Kulkarni',
        retailerAddress: 'Hadapsar, Pune',
        retailerPhone: '+919822001122',
        items: const [
          InvoiceLineItemEntity(
            productId: 'p1',
            productName: 'Buffalo Full Cream Milk',
            packSize: '1L',
            quantity: 20,
            crateCount: 2,
            unitPrice: 68.0,
            lineTotal: 1360.0,
          ),
        ],
        subtotal: 1360.0,
        deliveryFee: 0.0,
        totalAmount: 1360.0,
        paymentMethod: 'COD',
        paymentStatus: PaymentLifecycleStatus.pending,
        amountReceived: 0.0,
      );

      final bytes = await InvoicePdfBuilder.buildPdfBytes(entity);
      expect(bytes.length, greaterThan(500));
      expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    });

    test('AppLocalizations supports en, hi, mr invoice strings', () {
      for (final code in ['en', 'hi', 'mr']) {
        final l10n = AppLocalizations(Locale(code));
        expect(l10n.invoices.isNotEmpty, isTrue);
        expect(l10n.downloadPdfLabel.isNotEmpty, isTrue);
        expect(l10n.shareInvoiceLabel.isNotEmpty, isTrue);
        expect(l10n.nonGstCommercialInvoiceLabel.isNotEmpty, isTrue);
      }
    });
  });

  group('YM-015 Invoice Screens Widget Tests', () {
    testWidgets('InvoicesListScreen renders search, filters, and invoice cards',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            localizationsDelegates: [AppLocalizations.delegate],
            supportedLocales: AppLocalizations.supportedLocales,
            home: InvoicesListScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Invoices'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.textContaining('INV-'), findsWidgets);
    });

    testWidgets('InvoiceDetailScreen renders historical invoice details',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            localizationsDelegates: [AppLocalizations.delegate],
            supportedLocales: AppLocalizations.supportedLocales,
            home: InvoiceDetailScreen(invoiceId: 'INV-2026-1049'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Commercial Invoice (Non-GST)'), findsOneWidget);
      expect(find.text('View Order'), findsOneWidget);
    });
  });
}
