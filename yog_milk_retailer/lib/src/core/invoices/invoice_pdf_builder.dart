import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../mock_engine/contracts/invoice_repository.dart';

/// Builds a clean multi-page Non-GST Commercial Invoice PDF from historical
/// [CommercialInvoiceEntity] snapshots when an archived Storage PDF is not yet present.
class InvoicePdfBuilder {
  InvoicePdfBuilder._();

  static Future<Uint8List> buildPdfBytes(CommercialInvoiceEntity invoice) async {
    final doc = pw.Document();
    final dateStr = DateFormat('dd MMM yyyy').format(invoice.invoiceDate);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          // Header
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xFF14244D),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      invoice.supplierBusinessName,
                      style: pw.TextStyle(
                        color: const PdfColor.fromInt(0xFFFFFFFF),
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      invoice.supplierTagline,
                      style: const pw.TextStyle(
                        color: PdfColor.fromInt(0xFFFFFFFF),
                        fontSize: 8,
                      ),
                    ),
                    if (invoice.supplierFssaiNumber.isNotEmpty) ...[
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'FSSAI: ${invoice.supplierFssaiNumber}',
                        style: const pw.TextStyle(
                          color: PdfColor.fromInt(0xFFFFFFFF),
                          fontSize: 8,
                        ),
                      ),
                    ],
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'INVOICE',
                      style: pw.TextStyle(
                        color: const PdfColor.fromInt(0xFFFFFFFF),
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'Commercial Invoice (Non-GST)',
                      style: const pw.TextStyle(
                        color: PdfColor.fromInt(0xFFFFFFFF),
                        fontSize: 8,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Status: ${invoice.invoiceStatus}',
                      style: pw.TextStyle(
                        color: const PdfColor.fromInt(0xFFFFFFFF),
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),

          // Metadata & Billed To
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'BILLED TO',
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey700,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      invoice.retailerBusinessName,
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (invoice.retailerOwnerName.isNotEmpty)
                      pw.Text(
                        'Proprietor: ${invoice.retailerOwnerName}',
                        style: const pw.TextStyle(fontSize: 9),
                      ),
                    if (invoice.retailerAddress.isNotEmpty)
                      pw.Text(
                        invoice.retailerAddress,
                        style: const pw.TextStyle(fontSize: 9),
                      ),
                    if (invoice.retailerPhone.isNotEmpty)
                      pw.Text(
                        'Ph: ${invoice.retailerPhone}',
                        style: const pw.TextStyle(fontSize: 9),
                      ),
                  ],
                ),
              ),
              pw.SizedBox(width: 20),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'Invoice No: ${invoice.invoiceNumber}',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text('Date: $dateStr', style: const pw.TextStyle(fontSize: 9)),
                  pw.Text(
                    'Order Ref: ${invoice.orderCode}',
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                  pw.Text(
                    'Payment: ${invoice.paymentMethod}',
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 16),

          // Items Table
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFFAF8F2),
            ),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.center,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerRight,
            },
            headers: ['Sr.', 'Product', 'Unit', 'Qty', 'Unit Price', 'Line Total'],
            data: List.generate(invoice.items.length, (i) {
              final item = invoice.items[i];
              return [
                '${i + 1}',
                item.productName,
                item.packSize,
                '${item.quantity}',
                'Rs. ${item.unitPrice.toStringAsFixed(2)}',
                'Rs. ${item.lineTotal.toStringAsFixed(2)}',
              ];
            }),
          ),
          pw.SizedBox(height: 16),

          // Financial Summary
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Container(
              width: 220,
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: const PdfColor.fromInt(0xFFFAF8F2),
                border: pw.Border.all(
                  color: const PdfColor.fromInt(0xFFCBD5E1),
                ),
              ),
              child: pw.Column(
                children: [
                  _summaryRow('Subtotal', 'Rs. ${invoice.subtotal.toStringAsFixed(2)}'),
                  _summaryRow(
                    'Delivery Charges',
                    invoice.deliveryFee > 0
                        ? 'Rs. ${invoice.deliveryFee.toStringAsFixed(2)}'
                        : 'FREE',
                  ),
                  if (invoice.discountAmount > 0)
                    _summaryRow(
                      'Discount',
                      '-Rs. ${invoice.discountAmount.toStringAsFixed(2)}',
                    ),
                  pw.Divider(color: PdfColors.grey500),
                  _summaryRow(
                    'Invoice Total',
                    'Rs. ${invoice.totalAmount.toStringAsFixed(2)}',
                    bold: true,
                  ),
                  pw.SizedBox(height: 4),
                  _summaryRow(
                    'Amount Paid',
                    'Rs. ${invoice.amountReceived.toStringAsFixed(2)}',
                  ),
                  _summaryRow(
                    'Outstanding Balance',
                    'Rs. ${invoice.amountDue.toStringAsFixed(2)}',
                    bold: true,
                  ),
                ],
              ),
            ),
          ),
          pw.SizedBox(height: 20),

          // Non-GST Declaration
          pw.Divider(color: PdfColors.grey300),
          pw.Text(
            'NON-GST COMMERCIAL INVOICE',
            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            invoice.returnMemo?.isNotEmpty == true
                ? invoice.returnMemo!
                : 'Pure agricultural dairy produce. Exempt from GST under current operations.',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _summaryRow(String label, String value, {bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}
