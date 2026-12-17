import 'package:flutter/material.dart';
import '../../localization/app_localizations.dart';
import '../tokens/app_colors.dart';
import '../tokens/app_radius.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_typography.dart';

/// Debt restriction alert banner.
/// Enforces Business Rule 4.4: The "One Pending-Payment" Ordering Restriction.
/// A retailer cannot place a new order if any prior order has Payment Status = PENDING.
class PendingPaymentAlertCard extends StatelessWidget {
  final String orderCode;
  final double pendingAmount;
  final String paymentMethod; // e.g. "Cash on Delivery (COD)"
  final VoidCallback onViewOrder;

  const PendingPaymentAlertCard({
    super.key,
    required this.orderCode,
    required this.pendingAmount,
    required this.paymentMethod,
    required this.onViewOrder,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.statusErrorContainer,
        borderRadius: AppRadius.radiusXl,
        border: Border.all(color: AppColors.statusErrorBorder, width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A9F1239),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              color: AppColors.statusError,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.priority_high_rounded,
              color: Colors.white,
              size: 19,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.debtBlockTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleSmall.copyWith(
                    color: AppColors.onStatusError,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.trParams(
                    'Order #{orderCode} • ₹{amount} due ({method})',
                    {
                      'orderCode': orderCode,
                      'amount': pendingAmount.toStringAsFixed(2),
                      'method': l10n.paymentMethodLabel(paymentMethod),
                    },
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.onStatusError.withValues(alpha: 0.85),
                    fontSize: 12,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          OutlinedButton(
            onPressed: onViewOrder,
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.onStatusError,
              minimumSize: const Size(0, 34),
              side: const BorderSide(
                color: AppColors.statusErrorBorder,
                width: 1,
              ),
              shape: const RoundedRectangleBorder(
                borderRadius: AppRadius.radiusPill,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.tr('View Details'),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.onStatusError,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.arrow_forward_rounded,
                  size: 14,
                  color: AppColors.onStatusError,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
