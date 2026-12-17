library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/design_system/tokens/app_colors.dart';
import '../../core/design_system/tokens/app_radius.dart';
import '../../core/design_system/tokens/app_spacing.dart';
import '../../core/design_system/tokens/app_typography.dart';
import '../../core/design_system/widgets/yog_button.dart';
import '../../core/design_system/widgets/yog_dairy_artwork.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/mock_engine/contracts/invoice_repository.dart';
import '../../core/mock_engine/invoice_controller.dart';

/// Commercial Non-GST Invoice Details Screen.
/// Follows Rule 4.5: Non-GST Commercial Billing.
/// Absolutely NO GSTIN, CGST, SGST, IGST, or HSN codes.
class InvoiceDetailScreen extends ConsumerStatefulWidget {
  final String invoiceId;

  const InvoiceDetailScreen({
    super.key,
    required this.invoiceId,
  });

  @override
  ConsumerState<InvoiceDetailScreen> createState() =>
      _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends ConsumerState<InvoiceDetailScreen> {
  CommercialInvoiceEntity? _invoice;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final inv = await ref
          .read(invoicesProvider.notifier)
          .fetchInvoiceDetail(widget.invoiceId);
      if (!mounted) return;
      setState(() {
        _invoice = inv;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final invoice = _invoice;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: Text(
          l10n.nonGstCommercialInvoiceLabel,
          style: AppTypography.titleMedium.copyWith(
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
      bottomNavigationBar: invoice == null
          ? null
          : Container(
              padding: const EdgeInsets.all(AppSpacing.base),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AppColors.borderSubtle)),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: YogButton.outline(
                        label: l10n.viewOrder,
                        icon: const Icon(Icons.receipt_rounded, size: 16),
                        onPressed: () =>
                            context.push('/orders/${invoice.orderCode}'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: YogButton(
                        label: invoice.hasArchivedPdf
                            ? l10n.downloadPdfLabel
                            : l10n.previewInvoiceLabel,
                        icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                        onPressed: () => context
                            .push('/invoices/${invoice.invoiceNumber}/preview'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      body: _isLoading
          ? const Center(
              child: YogMilkDropLoader(size: 52),
            )
          : _errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline_rounded,
                            size: 44, color: AppColors.statusError),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          l10n.somethingWentWrongLabel,
                          style: AppTypography.titleMedium.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: AppTypography.bodySmall
                              .copyWith(color: AppColors.textMuted),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        YogButton(label: l10n.retryLabel, onPressed: _load),
                      ],
                    ),
                  ),
                )
              : invoice == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.receipt_long_outlined,
                                size: 48, color: AppColors.textMuted),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              l10n.invoiceUnavailableLabel,
                              style: AppTypography.titleMedium.copyWith(
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            YogButton.outline(
                              label: l10n.retryLabel,
                              onPressed: _load,
                            ),
                          ],
                        ),
                      ),
                    )
                  : _buildInvoiceBody(context, l10n, invoice),
    );
  }

  Widget _buildInvoiceBody(
    BuildContext context,
    AppLocalizations l10n,
    CommercialInvoiceEntity invoice,
  ) {
    final dateStr = DateFormat('dd MMM yyyy').format(invoice.invoiceDate);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.base),
      children: [
        // Supplier & Invoice Header
        Container(
          padding: const EdgeInsets.all(AppSpacing.base),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: AppRadius.radiusLg,
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      invoice.supplierBusinessName,
                      style: AppTypography.titleMedium.copyWith(
                        fontWeight: FontWeight.w900,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: invoice.isSettled
                          ? AppColors.statusSuccessContainer
                          : AppColors.statusWarningContainer,
                      borderRadius: AppRadius.radiusPill,
                    ),
                    child: Text(
                      l10n.statusLabel(invoice.invoiceStatus),
                      style: AppTypography.labelSmall.copyWith(
                        color: invoice.isSettled
                            ? AppColors.onStatusSuccess
                            : AppColors.onStatusWarning,
                        fontWeight: FontWeight.w800,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ],
              ),
              if (invoice.supplierAddress.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  invoice.supplierAddress,
                  style: AppTypography.bodySmall
                      .copyWith(color: AppColors.textMuted, fontSize: 12),
                ),
              ],
              if (invoice.supplierFssaiNumber.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  'FSSAI: ${invoice.supplierFssaiNumber}',
                  style: AppTypography.labelSmall
                      .copyWith(color: AppColors.textMuted, fontSize: 11),
                ),
              ],
              const Divider(height: 20),
              _kvRow(l10n.invoiceNumberLabel, invoice.invoiceNumber),
              _kvRow(l10n.invoiceDateLabel, dateStr),
              _kvRow(l10n.orderNumberLabel, invoice.orderCode),
              _kvRow(l10n.paymentStatusLabel,
                  '${l10n.paymentMethodLabel(invoice.paymentMethod)} · ${l10n.statusLabel(invoice.invoiceStatus)}'),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Historical Retailer Snapshot
        Container(
          padding: const EdgeInsets.all(AppSpacing.base),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: AppRadius.radiusLg,
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.tr('BILLED TO'),
                style: AppTypography.labelSmall.copyWith(
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                invoice.retailerBusinessName,
                style: AppTypography.titleSmall.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              if (invoice.retailerOwnerName.isNotEmpty)
                Text(
                  invoice.retailerOwnerName,
                  style: AppTypography.bodySmall,
                ),
              if (invoice.retailerAddress.isNotEmpty)
                Text(
                  invoice.retailerAddress,
                  style: AppTypography.bodySmall
                      .copyWith(color: AppColors.textMuted),
                ),
              if (invoice.retailerPhone.isNotEmpty)
                Text(
                  invoice.retailerPhone,
                  style: AppTypography.bodySmall
                      .copyWith(color: AppColors.textMuted),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Product Details (Historical invoice_items)
        Container(
          padding: const EdgeInsets.all(AppSpacing.base),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: AppRadius.radiusLg,
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.productLabel,
                style: AppTypography.titleSmall.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const Divider(height: 16),
              ...invoice.items.map(
                (it) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              it.productName,
                              style: AppTypography.bodyMedium.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              '${it.packSize} · ${l10n.quantityLabel}: ${it.quantity} · ${l10n.unitPriceLabel}: ₹${it.unitPrice.toStringAsFixed(2)}',
                              style: AppTypography.bodySmall.copyWith(
                                color: AppColors.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '₹${it.lineTotal.toStringAsFixed(2)}',
                        style: AppTypography.titleSmall.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Financial Summary
        Container(
          padding: const EdgeInsets.all(AppSpacing.base),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerHigh,
            borderRadius: AppRadius.radiusLg,
            border: Border.all(color: AppColors.borderOutline),
          ),
          child: Column(
            children: [
              _kvRow(
                  l10n.subtotalLabel, '₹${invoice.subtotal.toStringAsFixed(2)}'),
              _kvRow(
                l10n.deliveryChargesLabel,
                invoice.deliveryFee > 0
                    ? '₹${invoice.deliveryFee.toStringAsFixed(2)}'
                    : l10n.free,
              ),
              if (invoice.discountAmount > 0)
                _kvRow(l10n.tr('Discount'),
                    '-₹${invoice.discountAmount.toStringAsFixed(2)}'),
              const Divider(height: 16),
              _kvRow(
                l10n.invoiceTotalLabel,
                '₹${invoice.totalAmount.toStringAsFixed(2)}',
                bold: true,
              ),
              _kvRow(
                l10n.amountPaidLabel,
                '₹${invoice.amountReceived.toStringAsFixed(2)}',
              ),
              _kvRow(
                l10n.outstandingBalanceLabel,
                '₹${invoice.amountDue.toStringAsFixed(2)}',
                bold: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Non-GST Notice
        Text(
          l10n.tr('Pure agricultural dairy produce. Exempt from GST under current operations.'),
          textAlign: TextAlign.center,
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textMuted,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }

  Widget _kvRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            flex: 2,
            child: Text(
              label,
              style: AppTypography.bodySmall.copyWith(
                color: bold ? AppColors.textPrimary : AppColors.textMuted,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textPrimary,
                fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
