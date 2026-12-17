library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/design_system/tokens/app_colors.dart';
import '../../core/design_system/tokens/app_radius.dart';
import '../../core/design_system/tokens/app_spacing.dart';
import '../../core/design_system/tokens/app_typography.dart';
import '../../core/design_system/widgets/yog_empty_state.dart';
import '../../core/mock_engine/contracts/order_repository.dart';
import '../../core/mock_engine/contracts/payment_repository.dart';
import '../../core/mock_engine/payment_controller.dart';
import '../../core/localization/app_localizations.dart';
import 'widgets/payment_detail_sheet.dart';

/// Payment History Screen matching Stitch reference:
/// `yog_milk_payment_history`
/// Implements financial transaction ledger, COD pending debt tracker, and gateway attempt details.
class PaymentHistoryScreen extends ConsumerStatefulWidget {
  const PaymentHistoryScreen({super.key});

  @override
  ConsumerState<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends ConsumerState<PaymentHistoryScreen> {
  String _selectedTab = 'ALL'; // 'ALL' | 'SUCCESSFUL' | 'PENDING' | 'FAILED'

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final payments = ref.watch(paymentsProvider);
    final paymentNotifier = ref.read(paymentsProvider.notifier);

    final settledTotal = paymentNotifier.totalSettledAmount;
    final pendingTotal = paymentNotifier.totalPendingAmount;
    final settledCount = payments.where((p) => p.status == PaymentLifecycleStatus.paid).length;
    final pendingCount = payments.where((p) => p.status == PaymentLifecycleStatus.pending).length;
    final failedCount = payments.where((p) => p.status == PaymentLifecycleStatus.failed).length;

    // Filter transactions
    final filteredPayments = payments.where((p) {
      if (_selectedTab == 'SUCCESSFUL' && p.status != PaymentLifecycleStatus.paid) return false;
      if (_selectedTab == 'PENDING' && p.status != PaymentLifecycleStatus.pending) return false;
      if (_selectedTab == 'FAILED' && p.status != PaymentLifecycleStatus.failed) return false;
      return true;
    }).toList();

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
        title: Row(
          children: [
            const Icon(Icons.spa_rounded, color: AppColors.brandOrange, size: 20),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                l10n.tr('Payment History'),
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleMedium.copyWith(
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.receipt_long_rounded, color: Colors.white),
            tooltip: l10n.tr('View Invoices'),
            onPressed: () => context.push('/invoices'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          // 1. Financial Balance Bento Summary Card
          _buildBentoSummaryCard(settledTotal, settledCount, pendingTotal, pendingCount),
          const SizedBox(height: AppSpacing.md),

          // 2. Pending Payment Debt Notice (When Active)
          if (pendingTotal > 0) ...[
            _buildPendingPaymentAlert(pendingTotal),
            const SizedBox(height: AppSpacing.md),
          ],

          // 3. Segment Filter Tabs
          _buildFilterTabs(payments.length, settledCount, pendingCount, failedCount),
          const SizedBox(height: AppSpacing.md),

          // 4. Activity Section Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  l10n.tr('Recent Activity & Records'),
                  style: AppTypography.titleSmall.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  l10n.tr('Sattvic Ledger · Oct 2026'),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 10,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // 5. Transactions List
          if (filteredPayments.isEmpty)
            YogEmptyState(
              title: l10n.tr('No Transactions Found'),
              message: l10n.trParams(
                'There are no {tab} transactions in this period.',
                {'tab': l10n.tr(_selectedTab).toLowerCase()},
              ),
              icon: Icons.payments_outlined,
            )
          else
            ...filteredPayments.map((p) => _buildTransactionCard(context, p, paymentNotifier)),

          const SizedBox(height: AppSpacing.xxl),
        ],
      ),
    );
  }

  Widget _buildBentoSummaryCard(
    double settledTotal,
    int settledCount,
    double pendingTotal,
    int pendingCount,
  ) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusXl,
        border: Border.all(color: AppColors.borderSubtle),
        boxShadow: const [
          BoxShadow(
            color: Color(0x062B2118),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(Icons.verified_user_rounded, color: AppColors.secondary, size: 18),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.tr('Payment Summary'),
                        style: AppTypography.labelSmall.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerHigh,
                  borderRadius: AppRadius.radiusPill,
                ),
                child: Text(
                  l10n.tr('Oct 2026'),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: AppSpacing.md),
          Row(
            children: [
              // Settled Payments Box
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: AppRadius.radiusLg,
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.tr('Settled Payments'),
                        style: AppTypography.labelSmall.copyWith(
                          color: AppColors.textMuted,
                          fontSize: 10,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '₹${settledTotal.toStringAsFixed(0)}',
                                style: AppTypography.titleLarge.copyWith(
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            l10n.trParams('/ {count} ops', {'count': '$settledCount'}),
                            style: AppTypography.labelSmall.copyWith(
                              color: AppColors.textMuted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.check_circle_rounded, color: AppColors.statusSuccess, size: 12),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              l10n.tr('Morning drops clear'),
                              style: AppTypography.labelSmall.copyWith(
                                color: AppColors.statusSuccess,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),

              // Active COD Due Box
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: pendingTotal > 0 ? AppColors.surfaceContainerHigh : AppColors.surfaceContainerLow,
                    borderRadius: AppRadius.radiusLg,
                    border: Border.all(
                      color: pendingTotal > 0 ? AppColors.primary : AppColors.borderSubtle,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              l10n.tr('Active COD Due'),
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelSmall.copyWith(
                                color: pendingTotal > 0 ? AppColors.secondary : AppColors.textMuted,
                                fontWeight: FontWeight.w700,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          if (pendingTotal > 0)
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppColors.secondary,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '₹${pendingTotal.toStringAsFixed(0)}',
                                style: AppTypography.titleLarge.copyWith(
                                  fontWeight: FontWeight.w900,
                                  color: pendingTotal > 0 ? AppColors.secondary : AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            l10n.tr('due'),
                            style: AppTypography.labelSmall.copyWith(
                              color: AppColors.textMuted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        pendingTotal > 0
                            ? l10n.tr('Cash payment pending')
                            : l10n.tr('All paid up'),
                        style: AppTypography.labelSmall.copyWith(
                          color: pendingTotal > 0 ? AppColors.secondary : AppColors.textSecondary,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPendingPaymentAlert(double pendingAmount) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: AppColors.statusErrorContainer,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(color: AppColors.statusErrorBorder, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.error_outline_rounded, color: AppColors.statusError, size: 20),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  l10n.tr('Pending Cash on Delivery Collection'),
                  style: AppTypography.titleSmall.copyWith(
                    color: AppColors.onStatusError,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.statusError,
                  borderRadius: AppRadius.radiusPill,
                ),
                child: Text(
                  l10n.tr('Payment Due'),
                  style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.trParams(
              '₹{amount} is waiting for payment confirmation. Please complete or settle this payment before placing a new order.',
              {'amount': pendingAmount.toStringAsFixed(2)},
            ),
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterTabs(int total, int settled, int pending, int failed) {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildFilterChip('ALL', l10n.tr('All Payments'), total),
          _buildFilterChip('SUCCESSFUL', l10n.tr('Successful'), settled),
          _buildFilterChip('PENDING', l10n.tr('Pending COD'), pending, isWarning: pending > 0),
          _buildFilterChip('FAILED', l10n.tr('Failed'), failed, isError: failed > 0),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String key, String label, int count, {bool isWarning = false, bool isError = false}) {
    final isSelected = _selectedTab == key;

    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xs),
      child: InkWell(
        onTap: () => setState(() => _selectedTab = key),
        borderRadius: AppRadius.radiusPill,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : Colors.white,
            borderRadius: AppRadius.radiusPill,
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.borderSubtle,
            ),
          ),
          child: Row(
            children: [
              Text(
                label,
                style: AppTypography.labelSmall.copyWith(
                  color: isSelected
                      ? AppColors.onPrimary
                      : AppColors.textSecondary,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.secondary
                      : isError
                          ? AppColors.statusErrorContainer
                          : isWarning
                              ? AppColors.statusWarningContainer
                              : AppColors.surfaceContainerHigh,
                  borderRadius: AppRadius.radiusPill,
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: isSelected
                        ? AppColors.onPrimary
                        : isError
                            ? AppColors.statusError
                            : isWarning
                                ? AppColors.secondary
                                : AppColors.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTransactionCard(
    BuildContext context,
    PaymentTransactionEntity payment,
    PaymentNotifier notifier,
  ) {
    final l10n = AppLocalizations.of(context);
    final isSettled = payment.status == PaymentLifecycleStatus.paid;
    final isPending = payment.status == PaymentLifecycleStatus.pending;
    final isFailed = payment.status == PaymentLifecycleStatus.failed;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusXl,
        border: Border.all(
          color: isFailed
              ? AppColors.statusErrorBorder
              : isPending
                  ? AppColors.primary
                  : AppColors.borderSubtle,
          width: (isFailed || isPending) ? 1.5 : 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x062B2118),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Status chip, Amount & Order Code
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isSettled
                            ? AppColors.statusSuccessContainer
                            : isPending
                                ? AppColors.statusWarningContainer
                                : AppColors.statusErrorContainer,
                        borderRadius: AppRadius.radiusPill,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isSettled
                                ? Icons.check_circle_rounded
                                : isPending
                                    ? Icons.pending_actions_rounded
                                    : Icons.error_rounded,
                            size: 13,
                            color: isSettled
                                ? AppColors.statusSuccess
                                : isPending
                                    ? AppColors.secondary
                                    : AppColors.statusError,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              isSettled
                                  ? l10n.tr('Paid')
                                  : isPending
                                      ? l10n.tr('Pending COD')
                                      : l10n.tr('Failed'),
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelSmall.copyWith(
                                color: isSettled
                                    ? AppColors.onStatusSuccess
                                    : isPending
                                        ? AppColors.secondary
                                        : AppColors.statusError,
                                fontWeight: FontWeight.w800,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '₹${payment.amount.toStringAsFixed(2)}',
                      style: AppTypography.titleMedium.copyWith(
                        fontWeight: FontWeight.w900,
                        color: isFailed ? AppColors.statusError : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    l10n.tr('Order Code'),
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 9,
                    ),
                  ),
                  Text(
                    payment.orderCode,
                    style: AppTypography.labelSmall.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // Metadata Details Box
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: AppRadius.radiusMd,
            ),
            child: Column(
              children: [
                _buildRow(
                  l10n.tr('Method:'),
                  l10n.paymentMethodLabel(payment.methodType.displayLabel),
                  icon: Icons.payments_outlined,
                ),
                const SizedBox(height: 3),
                _buildRow(
                  l10n.tr('Reference:'),
                  payment.referenceNumber,
                  icon: Icons.tag_rounded,
                  isMonospace: true,
                ),
                const SizedBox(height: 3),
                _buildRow(
                  l10n.tr('Timestamp:'),
                  '${payment.timestamp.day.toString().padLeft(2, '0')}/${payment.timestamp.month.toString().padLeft(2, '0')}/${payment.timestamp.year} · ${payment.timestamp.hour.toString().padLeft(2, '0')}:${payment.timestamp.minute.toString().padLeft(2, '0')}',
                  icon: Icons.schedule_rounded,
                ),
              ],
            ),
          ),

          // Failure Callout
          if (isFailed && payment.failureReason != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.statusErrorContainer,
                borderRadius: AppRadius.radiusSm,
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded, size: 14, color: AppColors.statusError),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      l10n.tr(payment.failureReason!),
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.onStatusError,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    PaymentDetailSheet.show(
                      context,
                      payment: payment,
                      onSettleCod: isPending
                          ? () {
                              notifier.settleCodPayment(payment.id);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    l10n.trParams(
                                      'COD Payment for {code} recorded as PAID! Rule 4.4 restriction released.',
                                      {'code': payment.orderCode},
                                    ),
                                  ),
                                  backgroundColor: AppColors.statusSuccess,
                                ),
                              );
                            }
                          : null,
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.borderOutline),
                    shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusMd),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  child: Text(l10n.tr('View Details'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              if (isFailed) ...[
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => context.push('/cart'),
                    icon: const Icon(Icons.refresh_rounded, size: 14),
                    label: Text(l10n.tr('Retry Pay'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onPrimary,
                      shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusMd),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
              ] else if (isPending && !notifier.isLiveMode) ...[
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      notifier.settleCodPayment(payment.id);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            l10n.trParams(
                              'COD Payment for {code} marked PAID! Rule 4.4 restriction released.',
                              {'code': payment.orderCode},
                            ),
                          ),
                          backgroundColor: AppColors.statusSuccess,
                        ),
                      );
                    },
                    icon: const Icon(Icons.check_circle_outline_rounded, size: 14),
                    label: Text(l10n.tr('Simulate Paid'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.statusSuccess,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusMd),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
              ] else ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/invoices/${payment.invoiceNumber}/preview'),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 14),
                    label: Text(l10n.tr('Bill PDF'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textPrimary,
                      side: const BorderSide(color: AppColors.borderOutline),
                      shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusMd),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRow(String label, String value, {IconData? icon, bool isMonospace = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 13, color: AppColors.textMuted),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: (isMonospace ? AppTypography.labelSmall : AppTypography.bodySmall).copyWith(
              fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
            fontSize: 11,
            fontFamily: isMonospace ? 'monospace' : null,
          ),
        ),
        ),
      ],
    );
  }
}
