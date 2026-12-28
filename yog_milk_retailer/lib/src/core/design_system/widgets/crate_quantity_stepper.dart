import 'package:flutter/material.dart';
import '../../localization/app_localizations.dart';
import '../tokens/app_colors.dart';
import '../tokens/app_radius.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_typography.dart';

/// B2B Dairy Crate & Pouch Stepper.
/// Enables dairy shopkeepers to increment by pouch or by full dairy crate (12 pouches).
class CrateQuantityStepper extends StatelessWidget {
  final int quantity;
  final ValueChanged<int> onChanged;
  final int minQuantity;
  final int maxQuantity;
  final int unitsPerCrate;
  final bool showCrateCalculation;

  const CrateQuantityStepper({
    super.key,
    required this.quantity,
    required this.onChanged,
    this.minQuantity = 0,
    this.maxQuantity = 9999,
    this.unitsPerCrate = 12,
    this.showCrateCalculation = true,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final crateCount = quantity ~/ unitsPerCrate;
    final looseCount = quantity % unitsPerCrate;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFE6F0EC),
            borderRadius: AppRadius.radiusPill,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildStepButton(
                icon: Icons.remove,
                onTap: quantity > minQuantity
                    ? () => onChanged(
                        (quantity - 1).clamp(minQuantity, maxQuantity),
                      )
                    : null,
              ),
              Container(
                constraints: const BoxConstraints(minWidth: 34),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                alignment: Alignment.center,
                child: Text(
                  '$quantity',
                  style: AppTypography.titleMedium.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              _buildStepButton(
                icon: Icons.add,
                isPrimaryAccent: true,
                onTap: quantity < maxQuantity
                    ? () => onChanged(
                        (quantity + 1).clamp(minQuantity, maxQuantity),
                      )
                    : null,
              ),
            ],
          ),
        ),
        if (showCrateCalculation && quantity > 0) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.crateBreakdown(crateCount, looseCount),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.labelSmall.copyWith(
              color: AppColors.secondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStepButton({
    required IconData icon,
    required VoidCallback? onTap,
    bool isPrimaryAccent = false,
  }) {
    final isEnabled = onTap != null;
    if (isPrimaryAccent) {
      return InkWell(
        onTap: onTap,
        borderRadius: AppRadius.radiusPill,
        child: Container(
          width: 36,
          height: 36,
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: isEnabled ? AppColors.primary : AppColors.surfaceDisabled,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: 18,
            color: isEnabled ? Colors.white : AppColors.textDisabled,
          ),
        ),
      );
    }
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.radiusPill,
      child: Container(
        constraints: const BoxConstraints(
          minWidth: 40,
          minHeight: 40,
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: Icon(
          icon,
          size: 18,
          color: isEnabled ? AppColors.primary : AppColors.textDisabled,
        ),
      ),
    );
  }
}
