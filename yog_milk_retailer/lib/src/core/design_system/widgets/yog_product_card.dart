import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../localization/app_localizations.dart';
import '../tokens/app_colors.dart';
import '../tokens/app_radius.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_typography.dart';
import 'crate_quantity_stepper.dart';
import 'yog_button.dart';
import 'yog_dairy_artwork.dart';

/// B2B Wholesale Dairy Product Card.
/// Implements Stitch visual layout with crate calculations, Fat/SNF tags, and stepper.
class YogProductCard extends StatelessWidget {
  final String title;
  final String? categoryName;
  final String packSize;
  final double wholesalePrice;
  final int unitsPerCrate;
  final double? fatPercentage;
  final double? snfPercentage;
  final int currentQuantity;
  final ValueChanged<int> onQuantityChanged;
  final bool isAvailable;
  final bool isOrderingOpen;
  final String? imageUrl;
  final VoidCallback? onQuickAdd;
  final VoidCallback? onTap;

  const YogProductCard({
    super.key,
    required this.title,
    this.categoryName,
    required this.packSize,
    required this.wholesalePrice,
    required this.unitsPerCrate,
    this.fatPercentage,
    this.snfPercentage,
    required this.currentQuantity,
    required this.onQuantityChanged,
    this.isAvailable = true,
    this.isOrderingOpen = true,
    this.imageUrl,
    this.onQuickAdd,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cratePrice = wholesalePrice * unitsPerCrate;
    final dairyLabel = _resolveDairyLabel(l10n);

    return YogTapFeedback(
      enabled: onTap != null,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: AppRadius.radiusLg,
          border: Border.all(
            color: currentQuantity > 0
                ? AppColors.primary
                : AppColors.borderSubtle,
            width: currentQuantity > 0 ? 1.5 : 1.0,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x082B2118),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: AppRadius.radiusLg,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.base),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top row: Dairy Category & Pack Size + Availability
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xxs,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xxs,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainerHigh,
                                borderRadius: AppRadius.radiusPill,
                              ),
                              child: Text(
                                packSize,
                                style: AppTypography.labelSmall.copyWith(
                                  color: AppColors.onPrimaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (dairyLabel != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: AppSpacing.xxs,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: AppRadius.radiusPill,
                                  border: Border.all(
                                    color: AppColors.borderSubtle,
                                  ),
                                ),
                                child: Text(
                                  dairyLabel,
                                  style: AppTypography.labelSmall.copyWith(
                                    color: AppColors.secondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (!isAvailable)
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
                            l10n.outOfStock,
                            style: AppTypography.labelSmall.copyWith(
                              color: AppColors.onStatusError,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  // Product Title + Visual Dairy Thumbnail
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (imageUrl != null && imageUrl!.trim().isNotEmpty)
                        ClipRRect(
                          borderRadius: AppRadius.radiusMd,
                          child: CachedNetworkImage(
                            imageUrl: imageUrl!.trim(),
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            placeholder: (_, _) => _buildImageFallback(),
                            errorWidget: (_, _, _) => _buildImageFallback(),
                          ),
                        )
                      else
                        _buildImageFallback(),
                      const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.titleMedium.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),

                          // Fat & SNF badges (Dairy Industry Standard)
                          if (fatPercentage != null && snfPercentage != null)
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.xs,
                              ),
                              child: Text(
                                '${fatPercentage!.toStringAsFixed(1)}% FAT • ${snfPercentage!.toStringAsFixed(1)}% SNF',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelSmall.copyWith(
                                  color: AppColors.secondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),

                          // Crate rule subtitle
                          Text(
                            l10n.crateRuleLabel(unitsPerCrate, cratePrice),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: AppSpacing.lg),

                // Bottom row: Price and Stepper or Quick Add
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '₹${wholesalePrice.toStringAsFixed(2)}',
                              style: AppTypography.metricMedium,
                            ),
                          ),
                          Text(
                            l10n.tr('Wholesale / unit'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelSmall.copyWith(
                              color: AppColors.textMuted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    if (isAvailable && isOrderingOpen) ...[
                      if (currentQuantity == 0)
                        SizedBox(
                          height: 36,
                          child: YogButton(
                            label: l10n.tr('+ Crate'),
                            variant: YogButtonVariant.primary,
                            height: 36,
                            isFullWidth: false,
                            onPressed:
                                onQuickAdd ??
                                () => onQuantityChanged(unitsPerCrate),
                          ),
                        )
                      else
                        CrateQuantityStepper(
                          quantity: currentQuantity,
                          onChanged: onQuantityChanged,
                          unitsPerCrate: unitsPerCrate,
                        ),
                    ] else if (isAvailable && !isOrderingOpen) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xs,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceDisabled,
                          borderRadius: AppRadius.radiusPill,
                        ),
                        child: Text(
                          l10n.orderingClosed,
                          style: AppTypography.labelSmall.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }

  String? _resolveDairyLabel(AppLocalizations l10n) {
    final source = '${categoryName ?? ''} $title'.toLowerCase();
    if (source.contains('buffalo')) return l10n.buffaloMilk;
    if (source.contains('cow')) return l10n.cowMilk;
    return categoryName != null ? l10n.categoryLabel(categoryName!) : null;
  }

  Widget _buildImageFallback() {
    final source = '${categoryName ?? ''} $title'.toLowerCase();
    final variant = source.contains('buffalo')
        ? YogDairyIllustrationVariant.buffaloMilk
        : source.contains('cow')
        ? YogDairyIllustrationVariant.cowMilk
        : YogDairyIllustrationVariant.milkGlassPour;
    return Container(
      width: 64,
      height: 64,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceVedic,
        borderRadius: AppRadius.radiusMd,
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: YogDairyIllustration(variant: variant, size: 54),
    );
  }
}
