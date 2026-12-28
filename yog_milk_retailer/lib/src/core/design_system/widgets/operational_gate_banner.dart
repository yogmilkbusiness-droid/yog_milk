import 'package:flutter/material.dart';
import '../../localization/app_localizations.dart';
import '../tokens/app_colors.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_typography.dart';

/// Operational Gate Banner communicating the active status of the ordering window.
/// Enforces Business Rule 4.1: Automated Recurring Ordering Schedule (e.g. 07:00 to 17:00 IST).
class OperationalGateBanner extends StatelessWidget {
  final bool isOpen;
  final String? closesAtTime; // e.g. "05:00 PM"
  final String? nextOpenTime; // e.g. "Tomorrow at 07:00 AM"
  final String? closedReason;
  final String? exceptionName;
  final VoidCallback? onInfoTap;

  const OperationalGateBanner({
    super.key,
    required this.isOpen,
    this.closesAtTime,
    this.nextOpenTime,
    this.closedReason,
    this.exceptionName,
    this.onInfoTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bgColor = isOpen
        ? const Color(0xFFE6F0EC)
        : const Color(0xFFEEF2F7);
    final borderColor = isOpen
        ? const Color(0xFFC5DFD5)
        : const Color(0xFFD6DFEC);
    final iconColor = AppColors.primary;
    final textColor = AppColors.primary;

    final localizedNextOpen =
        (nextOpenTime != null && nextOpenTime!.isNotEmpty)
            ? l10n.tr(nextOpenTime!)
            : l10n.tr('Tomorrow at 07:00 AM');
    final nextSuffix = (nextOpenTime != null && nextOpenTime!.isNotEmpty)
        ? ' ${l10n.trParams('Next opening: {time}.', {'time': localizedNextOpen})}'
        : '';
    final closedBody = (closedReason != null && closedReason!.isNotEmpty)
        ? '${l10n.tr(closedReason!)}$nextSuffix'
        : l10n.trParams(
            'The ordering window is closed. We’ll notify you when ordering opens again ({time}).',
            {'time': localizedNextOpen},
          );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: 1.0),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              isOpen ? Icons.check_circle_outline : Icons.lock_clock_outlined,
              color: iconColor,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isOpen
                      ? l10n.orderingOpen
                      : (exceptionName != null && exceptionName!.isNotEmpty
                            ? '${l10n.tr('Order Window Closed')} · $exceptionName'
                            : l10n.tr('Order Window Closed')),
                  style: AppTypography.titleSmall.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isOpen
                      ? l10n.trParams(
                          'Orders accepted until {time}. Fresh morning dispatch guaranteed.',
                          {'time': closesAtTime ?? '05:00 PM'},
                        )
                      : closedBody,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          if (onInfoTap != null)
            IconButton(
              icon: Icon(Icons.info_outline, size: 18, color: textColor),
              onPressed: onInfoTap,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
        ],
      ),
    );
  }
}
