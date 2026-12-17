import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/design_system/tokens/app_colors.dart';
import '../../core/design_system/tokens/app_radius.dart';
import '../../core/design_system/tokens/app_spacing.dart';
import '../../core/design_system/tokens/app_typography.dart';
import '../../core/design_system/widgets/yog_button.dart';
import '../../core/design_system/widgets/yog_dairy_artwork.dart';
import '../../core/mock_engine/contracts/order_repository.dart';
import '../../core/mock_engine/order_controller.dart';
import '../../core/mock_engine/seed/mock_orders.dart';
import '../../core/localization/app_localizations.dart';

/// Dawn Delivery Tracking Screen matching Stitch reference:
/// `yog_milk_delivery_tracking`
class DeliveryTrackingScreen extends ConsumerWidget {
  final String orderId;

  const DeliveryTrackingScreen({super.key, required this.orderId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final orders = ref.watch(ordersProvider);
    final ordersMeta = ref.watch(ordersMetaProvider);
    final isLive = ref.read(ordersProvider.notifier).isLiveBacked;
    final order = orders.cast<OrderEntity?>().firstWhere(
      (o) => o?.id == orderId || o?.orderCode == orderId,
      orElse: () => isLive ? null : mockActiveOrder,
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
          title: Text(l10n.tr('Dawn Delivery Tracking')),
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
                        Icons.local_shipping_outlined,
                        size: 48,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        l10n.tr(
                          ordersMeta.errorMessage ??
                              'Delivery tracking details are unavailable.',
                        ),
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

    final isOutForDelivery =
        order.deliveryStatus == DeliveryLifecycleStatus.outForDelivery;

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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.tr('Dawn Delivery Tracking'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.titleMedium.copyWith(
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            Text(
              l10n.trParams('Order {code}', {'code': order.orderCode}),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelSmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppColors.textPrimary),
            tooltip: l10n.tr('Refresh Delivery Status'),
            onPressed: () =>
                ref.read(ordersProvider.notifier).fetchOrderById(orderId),
          ),
          Container(
            margin: const EdgeInsets.only(right: AppSpacing.base),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerHigh,
              borderRadius: AppRadius.radiusPill,
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.spa_rounded,
                  color: AppColors.secondary,
                  size: 13,
                ),
                const SizedBox(width: 4),
                Text(
                  l10n.tr('Sattvic A2'),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () =>
            ref.read(ordersProvider.notifier).fetchOrderById(orderId),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.base),
          children: [
            // 0. If delivery failed, display unsuccessful attempt banner
            if (order.deliveryStatus == DeliveryLifecycleStatus.failed) ...[
              _buildFailedDeliveryAlert(context, order),
              const SizedBox(height: AppSpacing.md),
            ],

            // 1. Header Card: Tracking Ref Code, Status Pill, Destination & Driver Info
            _buildTrackingHeaderCard(context, order, isOutForDelivery),
            const SizedBox(height: AppSpacing.md),

            // 1B. Assigned Driver Card (Driver Name & Phone Number only)
            _buildDriverInfoCard(context, order),
            const SizedBox(height: AppSpacing.md),

            // 2. 5-Stage Doorstep Delivery Timeline Stepper
            _buildDeliveryTimelineStepper(l10n, order),
            const SizedBox(height: AppSpacing.md),

            // 3. Special Delivery Instructions Card
            _buildSpecialInstructionsCard(l10n, order),
            const SizedBox(height: AppSpacing.md),

            // 4. Operations Team & Support Actions
            _buildOperationsContactButtons(context),
            const SizedBox(height: AppSpacing.lg),

            // 5. Sacred Dairy Assurance Footer
            _buildVedicFooter(l10n),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }

  Widget _buildFailedDeliveryAlert(BuildContext context, OrderEntity order) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: AppColors.errorContainer.withValues(alpha: 0.35),
        borderRadius: AppRadius.radiusXl,
        border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  color: AppColors.error,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.tr('DELIVERY STATUS'),
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w800,
                        fontSize: 9.5,
                        letterSpacing: 0.8,
                      ),
                    ),
                    Text(
                      l10n.tr('Delivery Attempt Unsuccessful'),
                      style: AppTypography.titleMedium.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: AppRadius.radiusMd,
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.door_front_door_outlined,
                      size: 16,
                      color: AppColors.secondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      l10n.tr('Drop Issue Noted'),
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.tr('Shop shutter was closed during morning delivery. Our team will call to deliver it again.'),
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrackingHeaderCard(
    BuildContext context,
    OrderEntity order,
    bool isOutForDelivery,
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.tr('DISPATCH REF CODE'),
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 10,
                      letterSpacing: 0.8,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        order.deliveryReference,
                        style: AppTypography.titleLarge.copyWith(
                          fontWeight: FontWeight.w900,
                          color: AppColors.textPrimary,
                          fontFamily: 'monospace',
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
                                l10n.trParams('Dispatch ref {ref} copied!', {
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
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isOutForDelivery
                      ? AppColors.infoLightBlue
                      : AppColors.surfaceContainerHigh,
                  borderRadius: AppRadius.radiusPill,
                  border: Border.all(
                    color: isOutForDelivery
                        ? AppColors.infoLightBlueBorder
                        : AppColors.borderSubtle,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('🚚 ', style: TextStyle(fontSize: 12)),
                    Text(
                      l10n.statusLabel(order.deliveryStatusLabel),
                      style: AppTypography.labelSmall.copyWith(
                        color: isOutForDelivery
                            ? AppColors.onInfoLightBlue
                            : AppColors.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: AppSpacing.base),

          // Destination
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: AppRadius.radiusMd,
                ),
                child: const Icon(
                  Icons.storefront_rounded,
                  size: 16,
                  color: AppColors.secondary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.tr('Drop Destination'),
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.textMuted,
                        fontSize: 10,
                      ),
                    ),
                    Text(
                      order.deliveryAddress,
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Displays ONLY the assigned Driver Name and Driver Phone Number to the retailer.
  Widget _buildDriverInfoCard(BuildContext context, OrderEntity order) {
    final l10n = AppLocalizations.of(context);
    final isAssigned =
        order.deliveryStatus != DeliveryLifecycleStatus.notAssigned;
    final driverName = isAssigned
        ? (order.driverName?.isNotEmpty == true
              ? order.driverName!
              : l10n.tr('Yog Milk Delivery Van'))
        : l10n.tr('Pending Assignment');
    final driverPhone = isAssigned
        ? (order.driverPhone?.isNotEmpty == true
              ? order.driverPhone!
              : l10n.tr('Contact Operations'))
        : l10n.tr('Will be shared once assigned');

    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusXl,
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(
              color: AppColors.surfaceContainerLow,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.person_rounded,
              color: AppColors.secondary,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.tr('DELIVERY DRIVER'),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 10,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  driverName,
                  style: AppTypography.titleSmall.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  driverPhone,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (isAssigned)
            IconButton(
              icon: const Icon(
                Icons.phone_in_talk_rounded,
                color: AppColors.secondary,
              ),
              tooltip: l10n.tr('Call Driver'),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      l10n.trParams('Calling {name} ({phone})...', {
                        'name': driverName,
                        'phone': driverPhone,
                      }),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildDeliveryTimelineStepper(AppLocalizations l10n, OrderEntity order) {
    final driverName = order.driverName ?? 'Santosh Jadhav';
    final driverPhone = order.driverPhone ?? '+91 98230 11223';
    final stages = [
      (
        DeliveryLifecycleStatus.notAssigned,
        l10n.tr('Not assigned'),
        l10n.tr('Order received and waiting for driver'),
        l10n.tr('Morning Batch Ready'),
      ),
      (
        DeliveryLifecycleStatus.assigned,
        l10n.tr('Assigned'),
        l10n.tr('Delivery driver assigned for morning delivery'),
        l10n.trParams('Driver: {name} • {phone}', {
          'name': driverName,
          'phone': driverPhone,
        }),
      ),
      (
        DeliveryLifecycleStatus.pickedUp,
        l10n.tr('Picked up'),
        l10n.tr('Order picked up from dairy hub'),
        l10n.tr('Packed for morning shop delivery'),
      ),
      (
        DeliveryLifecycleStatus.outForDelivery,
        l10n.tr('Out for delivery'),
        l10n.tr('On the way to your shop'),
        l10n.tr('“Packed safely in chilled crates.”'),
      ),
      (
        DeliveryLifecycleStatus.delivered,
        l10n.tr('Delivered'),
        l10n.tr('Delivered in morning slot'),
        l10n.tr('Delivered to shop & empty crates collected'),
      ),
    ];

    // Determine current index based on deliveryStatus (or last reached non-failed stage)
    var currentStatusIndex = stages.indexWhere(
      (s) => s.$1 == order.deliveryStatus,
    );
    if (currentStatusIndex < 0 && order.deliveryHistory.isNotEmpty) {
      for (final h in order.deliveryHistory.reversed) {
        final idx = stages.indexWhere((s) => s.$1 == h.status);
        if (idx >= 0) {
          currentStatusIndex = idx;
          break;
        }
      }
    }
    final activeIndex = currentStatusIndex >= 0 ? currentStatusIndex : 0;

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
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        l10n.tr('Delivery Status Progress'),
                        style: AppTypography.titleMedium.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                l10n.trParams('Stage {step} of 5', {'step': '${activeIndex + 1}'}),
                style: AppTypography.labelSmall.copyWith(
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const Divider(height: AppSpacing.base),

          // Stepper Items
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: stages.length,
            itemBuilder: (context, index) {
              final stage = stages[index];
              final isCompleted = index <= activeIndex;
              final isCurrent = index == activeIndex;

              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Step Indicator
                    Column(
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: isCurrent
                                ? AppColors.primary
                                : isCompleted
                                ? AppColors.secondary
                                : AppColors.surfaceContainerLow,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isCompleted
                                  ? Colors.transparent
                                  : AppColors.borderOutline,
                            ),
                          ),
                          child: Icon(
                            isCompleted ? Icons.check_rounded : Icons.circle,
                            color: isCurrent
                                ? AppColors.onPrimary
                                : isCompleted
                                ? Colors.white
                                : AppColors.borderOutline,
                            size: isCompleted ? 16 : 8,
                          ),
                        ),
                        if (index < stages.length - 1)
                          Container(
                            width: 2,
                            height: 38,
                            color: isCompleted
                                ? AppColors.primary
                                : AppColors.borderSubtle,
                          ),
                      ],
                    ),
                    const SizedBox(width: AppSpacing.md),

                    // Stage Title & Descriptions
                    Expanded(
                      child: Container(
                        padding: isCurrent
                            ? const EdgeInsets.all(AppSpacing.sm)
                            : EdgeInsets.zero,
                        decoration: isCurrent
                            ? BoxDecoration(
                                color: AppColors.surfaceVedic,
                                borderRadius: AppRadius.radiusMd,
                                border: Border.all(
                                  color: AppColors.primary,
                                ),
                              )
                            : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    stage.$2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.titleSmall.copyWith(
                                      fontWeight: isCurrent
                                          ? FontWeight.w900
                                          : FontWeight.w700,
                                      color: isCompleted
                                          ? AppColors.textPrimary
                                          : AppColors.textMuted,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                if (isCurrent)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      borderRadius: AppRadius.radiusPill,
                                    ),
                                    child: Text(
                                      l10n.tr('Active Now'),
                                      style: const TextStyle(
                                        color: AppColors.onPrimary,
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              stage.$3,
                              style: AppTypography.bodySmall.copyWith(
                                color: isCompleted
                                    ? AppColors.textSecondary
                                    : AppColors.textMuted,
                                fontSize: 11,
                              ),
                            ),
                            if (isCurrent) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    size: 11,
                                    color: AppColors.secondary,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      stage.$4,
                                      style: AppTypography.labelSmall.copyWith(
                                        color: AppColors.secondary,
                                        fontStyle: FontStyle.italic,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSpecialInstructionsCard(AppLocalizations l10n, OrderEntity order) {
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
                Icons.assignment_late_outlined,
                color: AppColors.secondary,
                size: 18,
              ),
              const SizedBox(width: 6),
              Text(
                l10n.tr('Special Delivery Instructions'),
                style: AppTypography.titleSmall.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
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
                  '“${order.specialInstructions ?? l10n.tr('Insulated drop crate outside store shutter.')}”',
                  style: AppTypography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.tr('Please leave yesterday’s rinsed glass bottles and empty crates inside the designated canvas pouch for sterilization & refund.'),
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
  }

  Widget _buildOperationsContactButtons(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        YogButton(
          label: l10n.tr('Call Operations Dispatch (5:00 AM – 10:00 PM)'),
          icon: const Icon(Icons.call_rounded, size: 18),
          height: 48,
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  l10n.tr('Calling YOG MILK Pune Operations Desk (+91 20 2500 0000)...'),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        YogButton.outline(
          label: l10n.tr('WhatsApp Operations Helpdesk'),
          icon: const Icon(Icons.chat_rounded, size: 18),
          height: 46,
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  l10n.tr('Opening WhatsApp support channel (+91 98765 43210)...'),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildVedicFooter(AppLocalizations l10n) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.spa_rounded, size: 14, color: AppColors.secondary),
            const SizedBox(width: 4),
            Text(
              l10n.tr('YOG MILK · FROM NATURE TO NOURISH YOU'),
              style: AppTypography.labelSmall.copyWith(
                color: AppColors.textMuted,
                letterSpacing: 1.0,
                fontSize: 10,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          l10n.tr('Direct Farm Line: Western Maharashtra Agro Corridor · Pure Gir A2 Dairy Heritage'),
          style: AppTypography.labelSmall.copyWith(
            color: AppColors.textMuted,
            fontSize: 9,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
