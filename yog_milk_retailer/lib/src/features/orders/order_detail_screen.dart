import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/design_system/tokens/app_colors.dart';
import '../../core/design_system/tokens/app_radius.dart';
import '../../core/design_system/tokens/app_spacing.dart';
import '../../core/design_system/tokens/app_typography.dart';
import '../../core/design_system/widgets/yog_ambient_background.dart';
import '../../core/design_system/widgets/yog_button.dart';
import '../../core/design_system/widgets/yog_confirmation_dialog.dart';
import '../../core/design_system/widgets/yog_dairy_artwork.dart';
import '../../core/mock_engine/contracts/order_repository.dart';
import '../../core/mock_engine/order_controller.dart';
import '../../core/mock_engine/seed/mock_orders.dart';
import '../../core/localization/app_localizations.dart';

/// Comprehensive Order Detail Screen matching Stitch references:
/// - `yog_milk_order_detail_cod_pending`
/// - `yog_milk_order_detail_online_paid`
/// Strictly displays: Order code, Order date, Items, Quantities, Prices, Total,
/// Payment method, Payment status, Delivery reference, Delivery status, Status history.
class OrderDetailScreen extends ConsumerWidget {
  final String orderId;

  const OrderDetailScreen({super.key, required this.orderId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final orders = ref.watch(ordersProvider);
    final ordersMeta = ref.watch(ordersMetaProvider);
    final ordersNotifier = ref.read(ordersProvider.notifier);

    final order = orders.cast<OrderEntity?>().firstWhere(
      (o) => o?.id == orderId || o?.orderCode == orderId,
      orElse: () => ordersNotifier.isLiveBacked ? null : mockActiveOrder,
    );

    if (order == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0.5,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: AppColors.textPrimary,
            ),
            onPressed: () => context.pop(),
          ),
          title: Text(l10n.tr('Order Details')),
        ),
        body: Center(
          child: ordersMeta.isLoading
              ? const YogMilkDropLoader(size: 52)
              : Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.receipt_long_outlined,
                        size: 48,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        l10n.tr(ordersMeta.errorMessage ?? 'Order not found.'),
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      YogButton(
                        label: l10n.tr('Retry'),
                        isFullWidth: false,
                        onPressed: () => ref
                            .read(ordersProvider.notifier)
                            .fetchOrderById(orderId),
                      ),
                    ],
                  ),
                ),
        ),
      );
    }

    final isPaymentPending =
        order.paymentStatus == PaymentLifecycleStatus.pending;
    final isCOD = order.paymentMethod.toUpperCase() == 'COD';
    final canCancel = order.isOrderActive;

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
          l10n.tr('Order Details'),
          style: AppTypography.titleMedium.copyWith(
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.share_outlined,
              color: Colors.white,
            ),
            tooltip: l10n.tr('Share Order'),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    l10n.trParams('Sharing reference for {code}', {
                      'code': order.orderCode,
                    }),
                  ),
                  duration: const Duration(seconds: 1),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.receipt_long_rounded, color: AppColors.textPrimary),
            tooltip: l10n.tr('View Invoice'),
            onPressed: () {
              final refId = order.invoiceNumber ?? order.orderCode;
              context.push('/invoices/$refId');
            },
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(AppSpacing.base),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.borderSubtle)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              if (canCancel) ...[
                Expanded(
                  child: YogButton.outline(
                    label: l10n.tr('Cancel Order'),
                    icon: const Icon(Icons.cancel_outlined, size: 16),
                    height: 48,
                    onPressed: () {
                      YogConfirmationDialog.show(
                        context,
                        title: l10n.tr('Cancel Order'),
                        message: l10n.trParams(
                          'Are you sure you want to cancel {code}? This can only be done before morning batch dispatch.',
                          {'code': order.orderCode},
                        ),
                        confirmLabel: l10n.tr('Confirm Cancel'),
                        isDestructive: true,
                      ).then((confirmed) async {
                        if (confirmed == true && context.mounted) {
                          try {
                            final cancelled = await ordersNotifier
                                .cancelOrderAsync(order.id);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  cancelled != null ||
                                          ordersNotifier.isLiveBacked
                                      ? l10n.trParams(
                                          'Order {code} has been cancelled.',
                                          {'code': order.orderCode},
                                        )
                                      : l10n.tr('This order can no longer be cancelled.'),
                                ),
                                backgroundColor: AppColors.statusError,
                              ),
                            );
                          } catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  l10n.tr(e.toString().replaceFirst('Exception: ', '')),
                                ),
                                backgroundColor: AppColors.statusError,
                              ),
                            );
                          }
                        }
                      });
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              Expanded(
                child: YogButton(
                  label: l10n.tr('Track Delivery'),
                  icon: const Icon(Icons.local_shipping_outlined, size: 18),
                  height: 48,
                  onPressed: () {
                    context.push('/orders/${order.id}/tracking');
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      body: YogAmbientBackground(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.base),
          children: [
          // 1. Order Code Reference Chip Card
          _buildOrderReferenceCard(context, order),
          const SizedBox(height: AppSpacing.sm),

          // 2. Status Summary Banner (Amber for COD Pending, Green for Online Paid)
          _buildStatusBanner(l10n, order, isPaymentPending),
          const SizedBox(height: AppSpacing.sm),

          // 3. Three Independent Status Chips (Order, Payment, Delivery)
          _buildTriadStatusRow(l10n, order, isPaymentPending),
          const SizedBox(height: AppSpacing.md),

          // 4. Delivery Drop Details Card (With Delivery Reference)
          _buildDeliveryDropCard(context, order),
          const SizedBox(height: AppSpacing.md),

          // 5. Items Ordered Card (Name, packSize, quantities, rates, line totals)
          _buildItemsOrderedCard(l10n, order),
          const SizedBox(height: AppSpacing.md),

          // 6. Commercial Non-GST Bill Breakdown
          _buildBillBreakdownCard(context, order),
          const SizedBox(height: AppSpacing.md),

          // 7. Payment Mode & Settlement Ref
          _buildPaymentSection(l10n, order, isCOD, isPaymentPending),
          const SizedBox(height: AppSpacing.md),

          // 8. Vertical Order Progression Timeline (Status History)
          _buildOrderProgressionTimeline(l10n, order),
          const SizedBox(height: 100), // Space for sticky bottom bar
        ],
      ),
      ),
    );
  }

  Widget _buildOrderReferenceCard(BuildContext context, OrderEntity order) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerHigh,
                    borderRadius: AppRadius.radiusMd,
                  ),
                  child: const Icon(
                    Icons.receipt_long_rounded,
                    color: AppColors.secondary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.tr('ORDER REFERENCE'),
                        style: AppTypography.labelSmall.copyWith(
                          color: AppColors.textMuted,
                          fontSize: 10,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Text(
                        order.orderCode,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleMedium.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: order.orderCode));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    l10n.trParams('Order code {code} copied!', {
                      'code': order.orderCode,
                    }),
                  ),
                  duration: const Duration(seconds: 1),
                ),
              );
            },
            icon: const Icon(Icons.content_copy_rounded, size: 14),
            label: Text(l10n.tr('Copy')),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              backgroundColor: AppColors.surfaceVedic,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBanner(AppLocalizations l10n, OrderEntity order, bool isPending) {
    if (isPending) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.base),
        decoration: BoxDecoration(
          color: AppColors.statusWarningContainer,
          borderRadius: AppRadius.radiusXl,
          border: Border.all(color: AppColors.statusWarningBorder),
        ),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: AppColors.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.pending_actions_rounded,
                    color: AppColors.secondary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              l10n.tr('Payment Pending'),
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.titleMedium.copyWith(
                                fontWeight: FontWeight.w800,
                                color: AppColors.onStatusWarning,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '₹${order.totalPayable.toStringAsFixed(2)}',
                              style: AppTypography.titleLarge.copyWith(
                                fontWeight: FontWeight.w900,
                                color: AppColors.onStatusWarning,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.tr('Payment stays pending until our delivery partner collects cash at your doorstep and admin confirms recording.'),
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.onStatusWarning,
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(
              height: AppSpacing.base,
              color: AppColors.statusWarningBorder,
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: AppColors.secondary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          l10n.tr('Awaiting Dawn Handover'),
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelSmall.copyWith(
                            color: AppColors.onStatusWarning,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.tr('Doorstep Cash (COD)'),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.onStatusWarning,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    } else {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.base),
        decoration: BoxDecoration(
          color: AppColors.statusSuccessContainer.withValues(alpha: 0.6),
          borderRadius: AppRadius.radiusXl,
          border: Border.all(
            color: AppColors.statusSuccess.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: AppColors.statusSuccess,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l10n.tr('Payment Confirmed'),
                        style: AppTypography.titleMedium.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.onStatusSuccess,
                        ),
                      ),
                      Text(
                        '₹${order.totalPayable.toStringAsFixed(2)}',
                        style: AppTypography.titleLarge.copyWith(
                          fontWeight: FontWeight.w900,
                          color: AppColors.onStatusSuccess,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    l10n.tr('Settled online via Razorpay Gateway · Invoice Generated'),
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.onStatusSuccess.withValues(alpha: 0.8),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildTriadStatusRow(AppLocalizations l10n, OrderEntity order, bool isPending) {
    return Row(
      children: [
        // Order Status
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerHigh,
              borderRadius: AppRadius.radiusMd,
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Column(
              children: [
                Text(
                  l10n.tr('Order'),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    l10n.statusLabel(order.orderStatusLabel),
                    maxLines: 1,
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.onPrimaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),

        // Payment Status
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              color: isPending
                  ? AppColors.statusWarningContainer
                  : AppColors.statusSuccessContainer,
              borderRadius: AppRadius.radiusMd,
              border: Border.all(
                color: isPending
                    ? AppColors.statusWarningBorder
                    : AppColors.statusSuccessBorder,
              ),
            ),
            child: Column(
              children: [
                Text(
                  l10n.tr('Payment'),
                  style: AppTypography.labelSmall.copyWith(
                    color: isPending
                        ? AppColors.onStatusWarning
                        : AppColors.onStatusSuccess,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    l10n.statusLabel(order.paymentStatusLabel),
                    maxLines: 1,
                    style: AppTypography.labelSmall.copyWith(
                      color: isPending
                          ? AppColors.onStatusWarning
                          : AppColors.onStatusSuccess,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),

        // Delivery Status
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: AppRadius.radiusMd,
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Column(
              children: [
                Text(
                  l10n.tr('Delivery'),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    l10n.statusLabel(order.deliveryStatusLabel),
                    maxLines: 1,
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDeliveryDropCard(BuildContext context, OrderEntity order) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusXl,
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(
                      Icons.local_shipping_rounded,
                      color: AppColors.secondary,
                      size: 18,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        l10n.tr('DELIVERY DROP DETAILS'),
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelSmall.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                children: [
                  Text(
                    order.deliveryReference,
                    style: AppTypography.labelSmall.copyWith(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(
                      Icons.content_copy_rounded,
                      size: 14,
                      color: AppColors.textMuted,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(text: order.deliveryReference),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            l10n.trParams('Delivery Ref {ref} copied!', {
                              'ref': order.deliveryReference,
                            }),
                          ),
                          duration: const Duration(seconds: 1),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            order.deliveryAddress,
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textPrimary,
              height: 1.4,
            ),
          ),
          if (order.specialInstructions != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.surfaceVedic,
                borderRadius: AppRadius.radiusMd,
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 15,
                    color: AppColors.secondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.trParams('Special Instruction: "{note}"', {
                        'note': order.specialInstructions!,
                      }),
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textPrimary,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildItemsOrderedCard(AppLocalizations l10n, OrderEntity order) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusXl,
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.inventory_2_rounded,
                    color: AppColors.secondary,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    l10n.tr('Items Ordered'),
                    style: AppTypography.titleMedium.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              Text(
                l10n.trParams('{items} Items · {units} Units', {
                  'items': '${order.items.length}',
                  'units': '${order.totalUnits}',
                }),
                style: AppTypography.labelSmall.copyWith(
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const Divider(height: AppSpacing.base),
          ...order.items.map((item) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.productName,
                          style: AppTypography.bodyMedium.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          '${item.packSize} • ${l10n.trParams('Qty: {qty} ({crates} crates)', {
                            'qty': '${item.quantity}',
                            'crates': '${item.crateCount}',
                          })}',
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                        Text(
                          '₹${item.unitPrice.toStringAsFixed(2)} / ${l10n.tr('unit')}',
                          style: AppTypography.labelSmall.copyWith(
                            color: AppColors.textMuted,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '₹${item.lineTotal.toStringAsFixed(2)}',
                    style: AppTypography.titleSmall.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildBillBreakdownCard(BuildContext context, OrderEntity order) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusXl,
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.tr('Bill Breakdown'),
                style: AppTypography.titleMedium.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerHigh,
                  borderRadius: AppRadius.radiusPill,
                ),
                child: Text(
                  l10n.tr('Non-GST Farm Bill'),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.onPrimaryContainer,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: AppSpacing.base),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(l10n.tr('Items Total'), style: AppTypography.bodySmall),
              Text(
                '₹${order.subtotal.toStringAsFixed(2)}',
                style: AppTypography.bodyMedium.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(l10n.tr('Delivery Charge'), style: AppTypography.bodySmall),
              Text(
                order.deliveryCharge == 0
                    ? l10n.tr('FREE')
                    : '₹${order.deliveryCharge.toStringAsFixed(2)}',
                style: AppTypography.bodyMedium.copyWith(
                  fontWeight: FontWeight.w700,
                  color: order.deliveryCharge == 0
                      ? AppColors.statusSuccess
                      : AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(l10n.tr('Chilled Packing'), style: AppTypography.bodySmall),
              Text(
                '₹0.00',
                style: AppTypography.bodyMedium.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const Divider(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.tr('Total Payable'),
                style: AppTypography.titleMedium.copyWith(
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                '₹${order.totalPayable.toStringAsFixed(2)}',
                style: AppTypography.headlineSmall.copyWith(
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          InkWell(
            onTap: () {
              final refId = order.invoiceNumber ?? order.orderCode;
              context.push('/invoices/$refId');
            },
            borderRadius: AppRadius.radiusMd,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.surfaceVedic,
                borderRadius: AppRadius.radiusMd,
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.description_outlined,
                    size: 16,
                    color: AppColors.secondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    l10n.tr('View Non-GST Commercial Bill (PDF)'),
                    style: AppTypography.labelMedium.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 11,
                    color: AppColors.secondary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentSection(AppLocalizations l10n, OrderEntity order, bool isCOD, bool isPending) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusXl,
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.payments_rounded,
                    color: AppColors.secondary,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    l10n.tr('Payment Details'),
                    style: AppTypography.titleMedium.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: isPending
                      ? AppColors.statusWarningContainer
                      : AppColors.statusSuccessContainer,
                  borderRadius: AppRadius.radiusPill,
                ),
                child: Text(
                  isPending ? l10n.tr('Pending Handover') : l10n.tr('Paid & Settled'),
                  style: AppTypography.labelSmall.copyWith(
                    color: isPending
                        ? AppColors.onStatusWarning
                        : AppColors.onStatusSuccess,
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: AppSpacing.base),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(l10n.tr('Payment Mode'), style: AppTypography.bodySmall),
              Text(
                isCOD
                    ? l10n.tr('Cash on Delivery (COD)')
                    : l10n.tr('Razorpay Gateway (Online)'),
                style: AppTypography.bodyMedium.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isPending ? l10n.tr('Amount Due') : l10n.tr('Amount Paid'),
                style: AppTypography.bodySmall,
              ),
              Text(
                '₹${order.totalPayable.toStringAsFixed(2)}',
                style: AppTypography.bodyMedium.copyWith(
                  fontWeight: FontWeight.w800,
                  color: isPending ? AppColors.secondary : AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(l10n.tr('Settlement Ref'), style: AppTypography.bodySmall),
              Text(
                isCOD
                    ? 'COD-PENDING-${order.orderCode.split('-').last}'
                    : 'RZP-SETTLED-${order.orderCode.split('-').last}',
                style: AppTypography.labelSmall.copyWith(
                  fontFamily: 'monospace',
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOrderProgressionTimeline(AppLocalizations l10n, OrderEntity order) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusXl,
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.timeline_rounded,
                color: AppColors.secondary,
                size: 18,
              ),
              const SizedBox(width: 6),
              Text(
                l10n.tr('Order Progression'),
                style: AppTypography.titleMedium.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const Divider(height: AppSpacing.base),
          ...order.statusHistory.map((milestone) {
            final isDone = milestone.isCompleted;

            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: isDone
                          ? AppColors.primary
                          : AppColors.surfaceContainerHigh,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isDone ? Icons.check_rounded : Icons.circle,
                      color: isDone
                          ? AppColors.onPrimary
                          : AppColors.borderOutline,
                      size: isDone ? 13 : 8,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              l10n.tr(milestone.title),
                              style: AppTypography.titleSmall.copyWith(
                                color: isDone
                                    ? AppColors.textPrimary
                                    : AppColors.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${milestone.timestamp.hour.toString().padLeft(2, '0')}:${milestone.timestamp.minute.toString().padLeft(2, '0')}',
                              style: AppTypography.labelSmall.copyWith(
                                color: AppColors.textMuted,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          l10n.tr(milestone.description),
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
