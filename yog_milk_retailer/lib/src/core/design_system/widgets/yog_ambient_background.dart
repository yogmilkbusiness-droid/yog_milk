import 'package:flutter/material.dart';
import '../tokens/app_colors.dart';

/// Soft Lavender (#EEF2FF) & Light Lavender (#E4EAFE) ambient background
/// matching the official YogMilk design system.
class YogAmbientBackground extends StatelessWidget {
  final Widget child;
  final bool showBottomWave;

  const YogAmbientBackground({
    super.key,
    required this.child,
    this.showBottomWave = true,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.softLavender,
                  Color(0xFFF6F8FF),
                  AppColors.softLavender,
                ],
                stops: [0.0, 0.52, 1.0],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _MilkAmbientPainter(showBottomWave: showBottomWave),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _MilkAmbientPainter extends CustomPainter {
  final bool showBottomWave;

  const _MilkAmbientPainter({required this.showBottomWave});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final topPath = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.34, 0)
      ..cubicTo(
        w * 0.30,
        h * 0.055,
        w * 0.16,
        h * 0.095,
        0,
        h * 0.135,
      )
      ..close();
    canvas.drawPath(
      topPath,
      Paint()..color = AppColors.surfaceContainerHigh.withValues(alpha: 0.72),
    );

    canvas.drawCircle(
      Offset(w * 0.95, h * 0.42),
      w * 0.18,
      Paint()..color = AppColors.surfaceContainerHigh.withValues(alpha: 0.45),
    );

    if (showBottomWave) {
      final bottomPath = Path()
        ..moveTo(w, h * 0.74)
        ..cubicTo(
          w * 0.78,
          h * 0.78,
          w * 0.80,
          h * 0.93,
          w * 0.60,
          h,
        )
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(
        bottomPath,
        Paint()..color = AppColors.surfaceContainerHigh.withValues(alpha: 0.78),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MilkAmbientPainter oldDelegate) =>
      oldDelegate.showBottomWave != showBottomWave;
}
