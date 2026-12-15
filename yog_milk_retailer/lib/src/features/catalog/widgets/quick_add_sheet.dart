import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/design_system/tokens/app_colors.dart';
import '../../../core/design_system/tokens/app_radius.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../../../core/design_system/widgets/yog_button.dart';
import '../../../core/design_system/widgets/yog_dairy_artwork.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/mock_engine/auth_controller.dart';
import '../../../core/mock_engine/cart_controller.dart';
import '../../../core/mock_engine/catalog_controller.dart';

/// Quick Add Usual Items Sheet matching Stitch reference:
/// `yog_milk_quick_add_usual_items`
class QuickAddSheet extends ConsumerWidget {
  const QuickAddSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const QuickAddSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final cartState = ref.watch(cartProvider);
    final cartNotifier = ref.read(cartProvider.notifier);
    final authState = ref.watch(authControllerProvider);
    final products = ref.watch(catalogProvider).retailerProducts;
    final retailer = authState.profile;

    final shopName = retailer?.businessName ?? 'Om Sai Dairy & Sweets';
    final address = retailer?.deliveryAddress ?? 'Shop No. 4, Kothrud, Pune';

    // Approved Cow Milk & Buffalo Milk popular items
    final available = products.where((p) => p.isAvailable).toList();
    final source = available.isNotEmpty ? available : products;
    final usualProducts = [
      for (int i = 0; i < source.length && i < 4; i++)
        (
          source[i],
          i == 0 ? 14 : 11 - (i * 2),
          source[i].categoryName.toLowerCase().contains('buffalo')
              ? 'BUFFALO MILK'
              : 'COW MILK',
        ),
    ];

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
          // Drag handle & Header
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
                            l10n.tr('Quick Add · Your Usual Items'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.headlineSmall.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.tr('Daily morning essentials & fast re-stock'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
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
                // 1. Ordering Window Notification Badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: AppRadius.radiusLg,
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.cloud_download_rounded,
                        color: AppColors.secondary,
                        size: 18,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          l10n.tr('Ordering open · closes today 5:00 PM'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelMedium.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.secondaryLight,
                          borderRadius: AppRadius.radiusPill,
                        ),
                        child: Text(
                          l10n.tr('Dawn Run'),
                          style: AppTypography.labelSmall.copyWith(
                            color: AppColors.secondary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // 2. Retailer Destination Card
                Container(
                  padding: const EdgeInsets.all(AppSpacing.base),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: AppRadius.radiusXl,
                    border: Border.all(color: AppColors.borderSubtle),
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.spa_rounded,
                                size: 16,
                                color: AppColors.secondary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                l10n.tr('FARM QUALITY CHECKED'),
                                style: AppTypography.labelSmall.copyWith(
                                  color: AppColors.secondary,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceContainerHigh,
                              borderRadius: AppRadius.radiusPill,
                            ),
                            child: Text(
                              l10n.tr('Morning Batch'),
                              style: AppTypography.labelSmall.copyWith(
                                color: AppColors.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        l10n.trParams(
                          "{shop}'s Daily Basket",
                          {'shop': shopName},
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleMedium.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Divider(height: AppSpacing.base),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_rounded,
                            size: 16,
                            color: AppColors.secondary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.tr('Configured for Dawn 5:30 AM drop'),
                                  style: AppTypography.labelSmall.copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  address,
                                  style: AppTypography.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // 3. Usual Items List
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      l10n.tr('USUAL MORNING RE-STOCK'),
                      style: AppTypography.labelMedium.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                    Text(
                      l10n.trParams(
                        '{count} Items Detected',
                        {'count': '${usualProducts.length}'},
                      ),
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),

                ...usualProducts.map((entry) {
                  final product = entry.$1;
                  final repeatCount = entry.$2;
                  final tag = entry.$3;
                  final qtyInCart = cartState.getQuantity(product.id);
                  final lineTotal = qtyInCart * product.wholesalePrice;

                  return Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: AppRadius.radiusXl,
                      border: Border.all(
                        color: qtyInCart > 0
                            ? AppColors.primary
                            : AppColors.borderSubtle,
                        width: qtyInCart > 0 ? 1.5 : 1.0,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Dairy Illustration Thumbnail
                        Container(
                          width: 54,
                          height: 54,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceVedic,
                            borderRadius: AppRadius.radiusMd,
                            border: Border.all(color: AppColors.borderSubtle),
                          ),
                          child: Center(
                            child: YogDairyIllustration(
                              variant: tag.contains('BUFFALO')
                                  ? YogDairyIllustrationVariant.buffaloMilk
                                  : YogDairyIllustrationVariant.cowMilk,
                              size: 42,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),

                        // Title & Details
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.repeat_rounded,
                                    size: 11,
                                    color: AppColors.secondary,
                                  ),
                                  const SizedBox(width: 3),
                                  Flexible(
                                    child: Text(
                                      l10n.trParams(
                                        'Ordered {count} times this month',
                                        {'count': '$repeatCount'},
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.labelSmall.copyWith(
                                        color: AppColors.secondary,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                product.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.titleMedium.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${product.packSize} • ${l10n.trParams('1 Crate = {units} pkts', {'units': '${product.unitsPerCrate}'})}',
                                style: AppTypography.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '₹${product.wholesalePrice.toStringAsFixed(2)} ${l10n.tr('/ unit')}',
                                style: AppTypography.labelSmall.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Action: + Crate button or Stepper
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (!product.isAvailable)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceContainerHigh,
                                  borderRadius: AppRadius.radiusMd,
                                ),
                                child: Text(
                                  l10n.outOfStock,
                                  style: AppTypography.labelSmall.copyWith(
                                    color: AppColors.textMuted,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              )
                            else if (qtyInCart == 0)
                              SizedBox(
                                height: 36,
                                child: YogButton(
                                  label: l10n.tr('+ Crate'),
                                  variant: YogButtonVariant.outline,
                                  height: 36,
                                  isFullWidth: false,
                                  onPressed: () {
                                    cartNotifier.addCrate(product);
                                  },
                                ),
                              )
                            else
                              Container(
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: AppRadius.radiusMd,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      constraints: const BoxConstraints(
                                        minWidth: 36,
                                        minHeight: 36,
                                      ),
                                      padding: EdgeInsets.zero,
                                      icon: const Icon(
                                        Icons.remove,
                                        size: 16,
                                        color: AppColors.onPrimary,
                                      ),
                                      onPressed: () {
                                        cartNotifier.decrementUnit(product);
                                      },
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 4),
                                      child: Text(
                                        '$qtyInCart',
                                        style: AppTypography.titleSmall.copyWith(
                                          color: AppColors.onPrimary,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      constraints: const BoxConstraints(
                                        minWidth: 36,
                                        minHeight: 36,
                                      ),
                                      padding: EdgeInsets.zero,
                                      icon: const Icon(
                                        Icons.add,
                                        size: 16,
                                        color: AppColors.onPrimary,
                                      ),
                                      onPressed: () {
                                        cartNotifier.incrementUnit(product);
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            if (qtyInCart > 0) ...[
                              const SizedBox(height: 4),
                              Text(
                                '₹${lineTotal.toStringAsFixed(2)}',
                                style: AppTypography.labelSmall.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),

          // Sticky Footer
          Container(
            padding: const EdgeInsets.all(AppSpacing.base),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: AppColors.borderSubtle),
              ),
            ),
            child: YogButton(
              label: cartState.isEmpty
                  ? l10n.emptyCartTitle
                  : l10n.trParams(
                      'View Basket · {units} items (₹{amount})',
                      {
                        'units': '${cartState.totalUnits}',
                        'amount': cartState.totalPayable.toStringAsFixed(2),
                      },
                    ),
              icon: const Icon(Icons.shopping_bag_outlined, size: 18),
              isFullWidth: true,
              height: 50,
              onPressed: cartState.isEmpty
                  ? null
                  : () {
                      Navigator.of(context).pop();
                      context.push('/cart');
                    },
            ),
          ),
        ],
      ),
    );
  }
}
