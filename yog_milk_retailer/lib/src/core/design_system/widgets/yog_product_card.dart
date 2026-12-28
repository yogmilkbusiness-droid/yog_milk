import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../localization/app_localizations.dart';
import '../tokens/app_colors.dart';
import '../tokens/app_radius.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_typography.dart';
import 'crate_quantity_stepper.dart';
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

    return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(
              color: Color(0x08142F68),
              blurRadius: 10,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Left: Soft pastel yellow circular product showcase matching Home
                  (imageUrl != null && imageUrl!.trim().isNotEmpty)
                      ? Container(
                          width: 78,
                          height: 78,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF4CC),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFE0C56E),
                              width: 1.2,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: CachedNetworkImage(
                            imageUrl: imageUrl!.trim(),
                            width: 66,
                            height: 66,
                            fit: BoxFit.contain,
                            placeholder: (_, _) => _buildImageFallback(),
                            errorWidget: (_, _, _) => _buildImageFallback(),
                          ),
                        )
                      : _buildImageFallback(),
                  const SizedBox(width: AppSpacing.md),
                  // Middle + Right: Title, FAT/SNF, Price, Crate Info, and Stepper/+Crate
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.titleSmall.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            if (!isAvailable)
                              Container(
                                margin: const EdgeInsets.only(left: 6),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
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
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (fatPercentage != null && snfPercentage != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            '${fatPercentage!.toStringAsFixed(1)}% FAT • ${snfPercentage!.toStringAsFixed(1)}% SNF',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelSmall.copyWith(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                              fontSize: 11.5,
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
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      '₹${wholesalePrice.toStringAsFixed(2)}',
                                      style: AppTypography.metricMedium.copyWith(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 19,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    currentQuantity > 0
                                        ? l10n.crateBreakdown(
                                            currentQuantity ~/ unitsPerCrate,
                                            currentQuantity % unitsPerCrate,
                                          )
                                        : l10n.crateRuleLabel(
                                            unitsPerCrate,
                                            cratePrice,
                                          ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.labelSmall.copyWith(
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
                                OutlinedButton(
                                  onPressed: onQuickAdd ??
                                      () => onQuantityChanged(unitsPerCrate),
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: const Color(0xFFE6F0EC),
                                    foregroundColor: AppColors.primary,
                                    minimumSize: const Size(0, 34),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 6,
                                    ),
                                    side: BorderSide.none,
                                    shape: const RoundedRectangleBorder(
                                      borderRadius: AppRadius.radiusPill,
                                    ),
                                  ),
                                  child: Text(
                                    l10n.tr('+ Crate'),
                                    style: AppTypography.labelSmall.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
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
            ),
          ),
        ),
      );
  }

  Widget _buildImageFallback() {
    final source = '${categoryName ?? ''} $title'.toLowerCase();
    final variant = source.contains('buffalo')
        ? YogDairyIllustrationVariant.buffaloMilk
        : source.contains('cow')
        ? YogDairyIllustrationVariant.cowMilk
        : YogDairyIllustrationVariant.milkGlassPour;
    return YogDairyIllustration(variant: variant, size: 78);
  }
}
