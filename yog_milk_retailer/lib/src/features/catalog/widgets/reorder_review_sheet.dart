import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/design_system/tokens/app_colors.dart';
import '../../../core/design_system/tokens/app_radius.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../../../core/design_system/widgets/yog_button.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/mock_engine/cart_controller.dart';
import '../../../core/mock_engine/catalog_controller.dart';
import '../../../core/mock_engine/contracts/catalog_repository.dart';
import '../../../core/mock_engine/contracts/order_repository.dart';
import '../../../core/mock_engine/seed/mock_orders.dart';

/// Reorder Review Bottom Sheet matching Stitch reference:
/// `yog_milk_reorder_review_sheet`
/// Allows reviewing past order items, checking live dawn-batch availability,
/// and cloning available items into a fresh cart without altering historical orders.
class ReorderReviewSheet extends ConsumerStatefulWidget {
  final OrderEntity pastOrder;

  const ReorderReviewSheet({
    super.key,
    required this.pastOrder,
  });

  static Future<void> show(
    BuildContext context, {
    OrderEntity? pastOrder,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ReorderReviewSheet(
        pastOrder: pastOrder ?? mockPastUsualOrder,
      ),
    );
  }

  @override
  ConsumerState<ReorderReviewSheet> createState() => _ReorderReviewSheetState();
}

class _ReorderReviewSheetState extends ConsumerState<ReorderReviewSheet> {
  late final Map<String, bool> _selectedItemIds;

  @override
  void initState() {
    super.initState();
    final products = ref.read(catalogProvider).products;
    // Default check all items that are currently in stock
    _selectedItemIds = {};
    for (final item in widget.pastOrder.items) {
      final product = products.cast<ProductEntity?>().firstWhere(
            (p) => p?.id == item.productId,
            orElse: () => null,
          );
      final isAvailable = product?.isAvailable ?? true;
      _selectedItemIds[item.productId] = isAvailable;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final products = ref.watch(catalogProvider).products;
    // Calculate total of currently selected items
    double updatedTotal = 0.0;
    int selectedCount = 0;

    for (final item in widget.pastOrder.items) {
      if (_selectedItemIds[item.productId] == true) {
        // Calculate based on fresh catalog wholesale price
        final product = products.cast<ProductEntity?>().firstWhere(
              (p) => p?.id == item.productId,
              orElse: () => null,
            );
        final price = product?.wholesalePrice ?? item.unitPrice;
        updatedTotal += price * item.quantity;
        selectedCount++;
      }
    }

    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Color(0x202B2118),
            blurRadius: 24,
            offset: Offset(0, -6),
          ),
        ],
      ),
      child: Column(
        children: [
          // Drag Handle & Header
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.base,
              AppSpacing.sm,
              AppSpacing.base,
              AppSpacing.sm,
            ),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.borderSubtle,
                      borderRadius: AppRadius.radiusPill,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.tr('Review Past Order'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.headlineSmall.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(
                                Icons.history_rounded,
                                size: 14,
                                color: AppColors.secondary,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  widget.pastOrder.orderCode,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.labelSmall.copyWith(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded,
                          color: AppColors.textPrimary),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Scrollable Body
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.base),
              children: [
                // 1. Dawn Batch Sync Banner (Rare Light Blue accent)
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.infoLightBlue,
                    borderRadius: AppRadius.radiusLg,
                    border: Border.all(color: AppColors.infoLightBlueBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.wb_twilight_rounded,
                        color: AppColors.onInfoLightBlue,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.tr("Tomorrow's Dawn Batch Sync"),
                              style: AppTypography.titleSmall.copyWith(
                                color: AppColors.onInfoLightBlue,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.tr(
                                'Wholesale prices and stock quotas updated for tomorrow dawn delivery.',
                              ),
                              style: AppTypography.bodySmall.copyWith(
                                color: AppColors.onInfoLightBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // 2. Section Heading
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      l10n.trParams(
                        'ORDER ITEMS ({count})',
                        {'count': '${widget.pastOrder.items.length}'},
                      ),
                      style: AppTypography.labelMedium.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                    Text(
                      l10n.trParams(
                        '{count} Selected',
                        {'count': '$selectedCount'},
                      ),
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.secondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),

                // 3. Items List
                ...widget.pastOrder.items.map((item) {
                  final product = products.cast<ProductEntity?>().firstWhere(
                        (p) => p?.id == item.productId,
                        orElse: () => null,
                      );
                  final isAvailable = product?.isAvailable ?? true;
                  final isChecked = _selectedItemIds[item.productId] ?? false;
                  final currentPrice = product?.wholesalePrice ?? item.unitPrice;
                  final lineTotal = currentPrice * item.quantity;

                  return InkWell(
                    onTap: isAvailable
                        ? () {
                            setState(() {
                              _selectedItemIds[item.productId] = !isChecked;
                            });
                          }
                        : null,
                    borderRadius: AppRadius.radiusLg,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: isAvailable ? Colors.white : AppColors.surfaceContainerLow,
                        borderRadius: AppRadius.radiusLg,
                        border: Border.all(
                          color: isChecked
                              ? AppColors.primary
                              : AppColors.borderSubtle,
                          width: isChecked ? 1.5 : 1.0,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Checkbox
                          Checkbox(
                            value: isChecked,
                            onChanged: isAvailable
                                ? (val) {
                                    setState(() {
                                      _selectedItemIds[item.productId] =
                                          val ?? false;
                                    });
                                  }
                                : null,
                            activeColor: AppColors.primary,
                            checkColor: AppColors.onPrimary,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          // Details
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.productName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.titleMedium.copyWith(
                                    color: isAvailable
                                        ? AppColors.textPrimary
                                        : AppColors.textMuted,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  l10n.trParams(
                                    '{pack} • Qty: {qty} ({crates} crates)',
                                    {
                                      'pack': item.packSize,
                                      'qty': '${item.quantity}',
                                      'crates': '${item.crateCount}',
                                    },
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                if (!isAvailable) ...[
                                  const SizedBox(height: AppSpacing.xs),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.sm,
                                      vertical: AppSpacing.xxs,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.statusErrorContainer,
                                      borderRadius: AppRadius.radiusPill,
                                    ),
                                    child: Text(
                                      l10n.tr(
                                        'Currently unavailable • Dawn quota full',
                                      ),
                                      style: AppTypography.labelSmall.copyWith(
                                        color: AppColors.onStatusError,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          // Line Price
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '₹${lineTotal.toStringAsFixed(2)}',
                              style: AppTypography.titleMedium.copyWith(
                                color: isAvailable
                                    ? AppColors.textPrimary
                                    : AppColors.textMuted,
                                fontWeight: FontWeight.w700,
                                decoration: isAvailable
                                    ? null
                                    : TextDecoration.lineThrough,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),

                const SizedBox(height: AppSpacing.md),

                // 4. Summary Breakdown Card
                Container(
                  padding: const EdgeInsets.all(AppSpacing.base),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: AppRadius.radiusLg,
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            l10n.tr('Previous order total'),
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            '₹${widget.pastOrder.subtotal.toStringAsFixed(2)}',
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.textMuted,
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.tr('Updated available total'),
                                style: AppTypography.titleMedium.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                l10n.trParams(
                                  '{count} items selected',
                                  {'count': '$selectedCount'},
                                ),
                                style: AppTypography.labelSmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            '₹${updatedTotal.toStringAsFixed(2)}',
                            style: AppTypography.headlineMedium.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: AppSpacing.lg),
                      Row(
                        children: [
                          const Icon(
                            Icons.wb_sunny_rounded,
                            size: 16,
                            color: AppColors.secondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            l10n.tr('Tomorrow 5:30 AM dawn drop'),
                            style: AppTypography.labelSmall.copyWith(
                              color: AppColors.secondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        l10n.tr(
                          'Commercial Non-GST Farm Bill • Prices confirmed at checkout',
                        ),
                        style: AppTypography.labelSmall.copyWith(
                          color: AppColors.textMuted,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Sticky Footer Actions
          Container(
            padding: const EdgeInsets.all(AppSpacing.base),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: AppColors.borderSubtle),
              ),
            ),
            child: Column(
              children: [
                YogButton(
                  label: l10n.trParams(
                    'Add available items to cart · ₹{amount}',
                    {'amount': updatedTotal.toStringAsFixed(2)},
                  ),
                  icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                  isFullWidth: true,
                  height: 50,
                  onPressed: selectedCount == 0
                      ? null
                      : () {
                          // Clone selected available items into cart safely
                          final cartNotifier = ref.read(cartProvider.notifier);
                          for (final item in widget.pastOrder.items) {
                            if (_selectedItemIds[item.productId] == true) {
                              final product = products.cast<ProductEntity?>().firstWhere(
                                    (p) => p?.id == item.productId,
                                    orElse: () => null,
                                  );
                              if (product != null && product.isAvailable) {
                                cartNotifier.setQuantity(product, item.quantity);
                              }
                            }
                          }

                          Navigator.of(context).pop();

                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                l10n.trParams(
                                  '{count} items added to your morning basket!',
                                  {'count': '$selectedCount'},
                                ),
                              ),
                              backgroundColor: AppColors.textPrimary,
                              action: SnackBarAction(
                                label: l10n.tr('View Cart'),
                                textColor: AppColors.secondaryLight,
                                onPressed: () {
                                  context.push('/cart');
                                },
                              ),
                            ),
                          );
                        },
                ),
                const SizedBox(height: AppSpacing.xs),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    l10n.tr('Cancel'),
                    style: AppTypography.labelLarge.copyWith(
                      color: AppColors.textSecondary,
                    ),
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
