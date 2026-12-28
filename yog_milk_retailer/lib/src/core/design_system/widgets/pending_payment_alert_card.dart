import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../localization/app_localizations.dart';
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
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEF4444), width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: CustomPaint(
              painter: const _AlertDashedCirclePainter(
                color: Color(0xFFDC2626),
              ),
              child: const Center(
                child: Icon(
                  Icons.currency_rupee_rounded,
                  color: Color(0xFFDC2626),
                  size: 20,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.trParams(
                    '₹{amount} due',
                    {'amount': pendingAmount.toStringAsFixed(2)},
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleMedium.copyWith(
                    color: const Color(0xFF9F1D2C),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '#$orderCode, ${l10n.paymentMethodLabel(paymentMethod)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall.copyWith(
                    color: const Color(0xFF7F1D1D),
                    fontSize: 12.5,
                    height: 1.3,
                  ),
                ),
                Text(
                  l10n.tr('Pay to place new orders'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall.copyWith(
                    color: const Color(0xFF7F1D1D),
                    fontSize: 12.5,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          ElevatedButton(
            onPressed: onViewOrder,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 38),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            ),
            child: Text(
              l10n.tr('View'),
              style: AppTypography.labelSmall.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AlertDashedCirclePainter extends CustomPainter {
  final Color color;

  const _AlertDashedCirclePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    final radius = math.min(size.width, size.height) / 2 - 1;
    final center = Offset(size.width / 2, size.height / 2);
    const dashCount = 24;
    const sweepPerStep = (2 * math.pi) / dashCount;

    for (int i = 0; i < dashCount; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        i * sweepPerStep,
        sweepPerStep * 0.56,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AlertDashedCirclePainter oldDelegate) =>
      oldDelegate.color != color;
}
