import 'package:flutter/material.dart';
import '../tokens/app_colors.dart';

/// Refined dairy-themed ambient background using Soft Lavender (#EEF2FF),
/// Light Lavender (#E4EAFE), Cream (#FFF7E8), and Soft Orange (#FFF0DF)
/// fluid waves and subtle milk-droplet silhouettes behind UI content.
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
              color: Color(0xFFF6F9F4),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _DairyFluidPainter(showBottomWave: showBottomWave),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _DairyFluidPainter extends CustomPainter {
  final bool showBottomWave;

  const _DairyFluidPainter({required this.showBottomWave});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Top-left flowing Light Lavender milk curve
    final topWave = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.48, 0)
      ..cubicTo(w * 0.36, h * 0.06, w * 0.18, h * 0.10, 0, h * 0.145)
      ..close();
    canvas.drawPath(
      topWave,
      Paint()..color = AppColors.surfaceContainerHigh.withValues(alpha: 0.72),
    );

    // 2. Top-right soft Cream accent arc
    final topCreamArc = Path()
      ..moveTo(w, 0)
      ..lineTo(w * 0.68, 0)
      ..cubicTo(w * 0.78, h * 0.045, w * 0.90, h * 0.065, w, h * 0.11)
      ..close();
    canvas.drawPath(
      topCreamArc,
      Paint()..color = AppColors.surfaceCream.withValues(alpha: 0.85),
    );

    // 3. Subtle floating milk-droplet silhouettes (mid-right & mid-left)
    _drawMilkDrop(
      canvas,
      center: Offset(w * 0.90, h * 0.34),
      radius: w * 0.055,
      color: AppColors.surfaceContainerHigh.withValues(alpha: 0.55),
    );
    _drawMilkDrop(
      canvas,
      center: Offset(w * 0.08, h * 0.56),
      radius: w * 0.040,
      color: AppColors.amberGoldContainer.withValues(alpha: 0.55),
    );

    if (showBottomWave) {
      // 4. Bottom-right dual-layer cream & lavender milk wave
      final bottomOuter = Path()
        ..moveTo(w, h * 0.72)
        ..cubicTo(w * 0.72, h * 0.76, w * 0.74, h * 0.92, w * 0.46, h)
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(
        bottomOuter,
        Paint()..color = AppColors.surfaceContainerHigh.withValues(alpha: 0.65),
      );

      final bottomInner = Path()
        ..moveTo(w, h * 0.80)
        ..cubicTo(w * 0.80, h * 0.84, w * 0.82, h * 0.95, w * 0.64, h)
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(
        bottomInner,
        Paint()..color = AppColors.surfaceCream.withValues(alpha: 0.80),
      );
    }
  }

  void _drawMilkDrop(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color color,
  }) {
    final drop = Path()
      ..moveTo(center.dx, center.dy - radius * 1.45)
      ..cubicTo(
        center.dx + radius * 0.95,
        center.dy - radius * 0.25,
        center.dx + radius,
        center.dy + radius * 0.85,
        center.dx,
        center.dy + radius,
      )
      ..cubicTo(
        center.dx - radius,
        center.dy + radius * 0.85,
        center.dx - radius * 0.95,
        center.dy - radius * 0.25,
        center.dx,
        center.dy - radius * 1.45,
      )
      ..close();
    canvas.drawPath(drop, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _DairyFluidPainter oldDelegate) =>
      oldDelegate.showBottomWave != showBottomWave;
}

/// Golden-orange curved wave separator used below the header on Orders & Bills.
class YogOrangeWaveDivider extends StatelessWidget {
  const YogOrangeWaveDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 18,
      child: CustomPaint(
        painter: _OrangeWavePainter(),
      ),
    );
  }
}

class _OrangeWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final fillPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          AppColors.warmCream,
          AppColors.brandOrange,
          AppColors.warmCream,
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(0, h * 0.45)
      ..cubicTo(w * 0.30, h * 0.05, w * 0.65, h * 0.95, w, h * 0.35);

    canvas.drawPath(path, fillPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
