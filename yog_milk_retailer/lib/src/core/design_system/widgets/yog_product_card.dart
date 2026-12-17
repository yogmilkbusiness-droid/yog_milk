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
      child: Column(
        children: [
          Material(
            color: currentQuantity > 0
                ? AppColors.softLavender.withValues(alpha: 0.35)
                : Colors.transparent,
            borderRadius: AppRadius.radiusLg,
            child: InkWell(
              onTap: onTap,
              borderRadius: AppRadius.radiusLg,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                  // Top row: Pack size warm pill + dairy/stock badge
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
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.amberGoldContainer,
                                borderRadius: AppRadius.radiusPill,
                              ),
                              child: Text(
                                packSize,
                                style: AppTypography.labelSmall.copyWith(
                                  color: AppColors.onStatusWarning,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                            if (dairyLabel != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.lightBlueBackground,
                                  borderRadius: AppRadius.radiusPill,
                                  border: Border.all(
                                    color: AppColors.borderSubtle,
                                  ),
                                ),
                                child: Text(
                                  dairyLabel,
                                  style: AppTypography.labelSmall.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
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
                            vertical: 3,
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

                  // Middle row: Image with soft lavender halo on left, details + price + stepper on right
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            colors: [
                              AppColors.softLavender,
                              AppColors.softLavender.withValues(alpha: 0.55),
                            ],
                          ),
                          shape: BoxShape.circle,
                        ),
                        padding: const EdgeInsets.all(6),
                        child: ClipOval(
                          child: imageUrl != null && imageUrl!.trim().isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: imageUrl!.trim(),
                                  width: 72,
                                  height: 72,
                                  fit: BoxFit.cover,
                                  placeholder: (_, _) => _buildImageFallback(),
                                  errorWidget: (_, _, _) => _buildImageFallback(),
                                )
                              : _buildImageFallback(),
                        ),
                      ),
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
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            if (fatPercentage != null &&
                                snfPercentage != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                '${fatPercentage!.toStringAsFixed(1)}% FAT • ${snfPercentage!.toStringAsFixed(1)}% SNF',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelSmall.copyWith(
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          '₹${wholesalePrice.toStringAsFixed(2)}',
                                          style: AppTypography.metricMedium
                                              .copyWith(
                                                color: AppColors.textPrimary,
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                      ),
                                      Text(
                                        l10n.tr('Wholesale / unit'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.labelSmall
                                            .copyWith(
                                              color: AppColors.textSecondary,
                                              fontSize: 11,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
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
                                            () => onQuantityChanged(
                                              unitsPerCrate,
                                            ),
                                      ),
                                    )
                                  else
                                    CrateQuantityStepper(
                                      quantity: currentQuantity,
                                      onChanged: onQuantityChanged,
                                      unitsPerCrate: unitsPerCrate,
                                      showCrateCalculation: false,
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
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  // Bottom row: Crate rule / breakdown
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      const Icon(
                        Icons.inventory_2_outlined,
                        size: 13,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          currentQuantity > 0
                              ? l10n.crateBreakdown(
                                  currentQuantity ~/ unitsPerCrate,
                                  currentQuantity % unitsPerCrate,
                                )
                              : l10n.crateRuleLabel(unitsPerCrate, cratePrice),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelSmall.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const Divider(height: 1, color: AppColors.borderSubtle),
      ],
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
