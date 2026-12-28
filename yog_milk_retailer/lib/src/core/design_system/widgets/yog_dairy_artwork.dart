import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../tokens/app_colors.dart';

enum YogDairyIllustrationVariant {
  heroDairy,
  milkSplash,
  milkGlassPour,
  milkBottle,
  cowMilk,
  buffaloMilk,
}

/// Minimal flat 2D dairy illustrations (milk splashes, pouring glass, milk bottle,
/// Cow Milk & Buffalo Milk emblems) tailored to Pure White + Soft Cream + Warm Orange.
class YogDairyIllustration extends StatelessWidget {
  final YogDairyIllustrationVariant variant;
  final double size;
  final bool showCircularFrame;

  const YogDairyIllustration({
    super.key,
    required this.variant,
    this.size = 56,
    this.showCircularFrame = true,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _DairyIllustrationPainter(
          variant,
          showCircularFrame: showCircularFrame,
        ),
      ),
    );
  }
}

/// Official YogMilk transparent crest framed over a soft cream halo & white milk splash.
class YogMilkDairyCrest extends StatelessWidget {
  final double size;

  const YogMilkDairyCrest({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          YogDairyIllustration(
            variant: YogDairyIllustrationVariant.milkSplash,
            size: size,
          ),
          Container(
            width: size * 0.68,
            height: size * 0.68,
            padding: EdgeInsets.all(size * 0.06),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Image.asset(
              'assets/images/yog_milk_logo_transparent.png',
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => YogDairyIllustration(
                variant: YogDairyIllustrationVariant.milkGlassPour,
                size: size * 0.54,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DairyIllustrationPainter extends CustomPainter {
  final YogDairyIllustrationVariant variant;
  final bool showCircularFrame;

  const _DairyIllustrationPainter(
    this.variant, {
    this.showCircularFrame = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final stroke = Paint()
      ..color = AppColors.textPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.038).clamp(1.2, 2.5)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (variant) {
      case YogDairyIllustrationVariant.heroDairy:
      case YogDairyIllustrationVariant.milkGlassPour:
        _paintMilkGlassPour(canvas, size, s, stroke);
        break;
      case YogDairyIllustrationVariant.milkSplash:
        _paintMilkSplash(canvas, size, s, stroke);
        break;
      case YogDairyIllustrationVariant.milkBottle:
        _paintMilkBottle(canvas, size, s, stroke);
        break;
      case YogDairyIllustrationVariant.cowMilk:
        _paintCowEmblem(canvas, size, s, stroke);
        break;
      case YogDairyIllustrationVariant.buffaloMilk:
        _paintBuffaloEmblem(canvas, size, s, stroke);
        break;
    }
  }

  void _paintMilkSplash(Canvas canvas, Size size, double s, Paint stroke) {
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      center,
      s * 0.45,
      Paint()..color = AppColors.surfaceVedic,
    );
    // Curved white milk splash crescent at base
    final splash = Path()
      ..moveTo(center.dx - s * 0.36, center.dy + s * 0.14)
      ..quadraticBezierTo(
        center.dx - s * 0.22,
        center.dy + s * 0.38,
        center.dx,
        center.dy + s * 0.34,
      )
      ..quadraticBezierTo(
        center.dx + s * 0.28,
        center.dy + s * 0.38,
        center.dx + s * 0.37,
        center.dy + s * 0.06,
      )
      ..quadraticBezierTo(
        center.dx + s * 0.18,
        center.dy + s * 0.24,
        center.dx - s * 0.36,
        center.dy + s * 0.14,
      )
      ..close();
    canvas.drawPath(splash, Paint()..color = Colors.white);

    // Subtle airborne orange & chilled droplets
    canvas.drawCircle(
      Offset(center.dx - s * 0.30, center.dy - s * 0.22),
      s * 0.055,
      Paint()..color = AppColors.primary,
    );
    _drawMilkDrop(
      canvas,
      Offset(center.dx + s * 0.31, center.dy - s * 0.22),
      s * 0.10,
      fill: AppColors.infoLightBlue,
      stroke: stroke,
    );
  }

  void _paintMilkGlassPour(Canvas canvas, Size size, double s, Paint stroke) {
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      center,
      s * 0.46,
      Paint()..color = AppColors.surfaceVedic,
    );

    // Dynamic white milk splash crown behind the glass
    final crown = Path()
      ..moveTo(center.dx - s * 0.32, center.dy + s * 0.16)
      ..quadraticBezierTo(
        center.dx - s * 0.36,
        center.dy - s * 0.02,
        center.dx - s * 0.22,
        center.dy + s * 0.06,
      )
      ..quadraticBezierTo(
        center.dx,
        center.dy - s * 0.08,
        center.dx + s * 0.24,
        center.dy + s * 0.04,
      )
      ..quadraticBezierTo(
        center.dx + s * 0.36,
        center.dy - s * 0.04,
        center.dx + s * 0.32,
        center.dy + s * 0.18,
      )
      ..quadraticBezierTo(
        center.dx,
        center.dy + s * 0.34,
        center.dx - s * 0.32,
        center.dy + s * 0.16,
      )
      ..close();
    canvas.drawPath(crown, Paint()..color = Colors.white);

    // Tapered glass outline
    final topW = s * 0.38;
    final botW = s * 0.28;
    final topY = center.dy - s * 0.12;
    final botY = center.dy + s * 0.29;
    final glass = Path()
      ..moveTo(center.dx - topW / 2, topY)
      ..lineTo(center.dx - botW / 2, botY)
      ..quadraticBezierTo(center.dx, botY + s * 0.04, center.dx + botW / 2, botY)
      ..lineTo(center.dx + topW / 2, topY)
      ..close();
    canvas.drawPath(glass, Paint()..color = Colors.white);

    // Rich milk fill inside glass
    final milk = Path()
      ..moveTo(center.dx - topW * 0.44, center.dy + s * 0.02)
      ..quadraticBezierTo(
        center.dx,
        center.dy - s * 0.02,
        center.dx + topW * 0.44,
        center.dy + s * 0.02,
      )
      ..lineTo(center.dx + botW * 0.47, botY - 1.5)
      ..quadraticBezierTo(center.dx, botY + s * 0.02, center.dx - botW * 0.47, botY - 1.5)
      ..close();
    canvas.drawPath(milk, Paint()..color = AppColors.primaryContainer);
    canvas.drawPath(glass, stroke);

    // Pouring milk stream & orange dawn arc
    final stream = Path()
      ..moveTo(center.dx + s * 0.24, center.dy - s * 0.34)
      ..quadraticBezierTo(
        center.dx + s * 0.04,
        center.dy - s * 0.22,
        center.dx,
        center.dy + s * 0.02,
      );
    canvas.drawPath(
      stream,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = (s * 0.075).clamp(2.2, 4.5)
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      stream,
      Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = (s * 0.025).clamp(1.0, 1.8)
        ..strokeCap = StrokeCap.round,
    );

    _drawMilkDrop(
      canvas,
      Offset(center.dx - s * 0.24, center.dy - s * 0.20),
      s * 0.11,
      fill: AppColors.infoLightBlue,
      stroke: stroke,
    );
  }

  void _paintMilkBottle(Canvas canvas, Size size, double s, Paint stroke) {
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      center,
      s * 0.46,
      Paint()..color = AppColors.surfaceVedic,
    );
    // White splash cushion beneath bottle
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + s * 0.29),
        width: s * 0.56,
        height: s * 0.16,
      ),
      Paint()..color = Colors.white,
    );
    _drawBottleShape(
      canvas,
      Offset(center.dx - s * 0.04, center.dy + s * 0.02),
      s * 0.64,
      stroke,
    );
    _drawMilkDrop(
      canvas,
      Offset(center.dx + s * 0.23, center.dy - s * 0.04),
      s * 0.14,
      fill: AppColors.primary,
      stroke: stroke,
    );
  }

  void _drawBottleShape(Canvas canvas, Offset center, double h, Paint stroke) {
    final w = h * 0.56;
    final left = center.dx - w / 2;
    final top = center.dy - h / 2;
    final neckW = w * 0.46;
    final neckLeft = center.dx - neckW / 2;

    final bottlePath = Path()
      ..moveTo(neckLeft, top + h * 0.14)
      ..lineTo(neckLeft, top + h * 0.28)
      ..quadraticBezierTo(left, top + h * 0.36, left, top + h * 0.48)
      ..lineTo(left, top + h * 0.88)
      ..quadraticBezierTo(left, top + h, left + w * 0.18, top + h)
      ..lineTo(left + w * 0.82, top + h)
      ..quadraticBezierTo(left + w, top + h, left + w, top + h * 0.88)
      ..lineTo(left + w, top + h * 0.48)
      ..quadraticBezierTo(
        left + w,
        top + h * 0.36,
        neckLeft + neckW,
        top + h * 0.28,
      )
      ..lineTo(neckLeft + neckW, top + h * 0.14)
      ..close();

    canvas.drawPath(bottlePath, Paint()..color = Colors.white);
    final milkRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(left + 1.5, top + h * 0.54, w - 3, h * 0.44),
      bottomLeft: Radius.circular(w * 0.16),
      bottomRight: Radius.circular(w * 0.16),
    );
    canvas.drawRRect(milkRect, Paint()..color = AppColors.primaryContainer);
    canvas.drawPath(bottlePath, stroke);

    final capRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(neckLeft - 1, top + h * 0.05, neckW + 2, h * 0.11),
      Radius.circular(h * 0.04),
    );
    canvas.drawRRect(capRect, Paint()..color = AppColors.primary);
    canvas.drawRRect(capRect, stroke);
  }

  void _paintCircularBadgeFrame(Canvas canvas, Offset center, double s) {
    // 1. Cream-yellow outer ring
    canvas.drawCircle(
      center,
      s * 0.49,
      Paint()..color = const Color(0xFFFFF4CC),
    );
    // 2. Crisp white inner circle
    canvas.drawCircle(
      center,
      s * 0.425,
      Paint()..color = Colors.white,
    );
    // 3. Golden-amber dashed border
    final dashPaint = Paint()
      ..color = const Color(0xFFD9A12B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.015).clamp(1.0, 2.8)
      ..strokeCap = StrokeCap.round;
    const dashCount = 44;
    const step = (2 * math.pi) / dashCount;
    final ringRect = Rect.fromCircle(center: center, radius: s * 0.425);
    for (int i = 0; i < dashCount; i++) {
      canvas.drawArc(ringRect, i * step, step * 0.52, false, dashPaint);
    }
  }

  void _paintCowEmblem(Canvas canvas, Size size, double s, Paint stroke) {
    final center = Offset(size.width / 2, size.height / 2);
    if (showCircularFrame) {
      _paintCircularBadgeFrame(canvas, center, s);
    }

    final u = showCircularFrame ? s : s * 1.45;
    const inkColor = Color(0xFF1B352D);
    const snoutFill = Color(0xFFFADAD8);
    final line = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = (u * 0.030).clamp(1.8, 7.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 1. Pointed horizontal triangular ears
    final leftEar = Path()
      ..moveTo(center.dx - u * 0.14, center.dy - u * 0.06)
      ..lineTo(center.dx - u * 0.27, center.dy - u * 0.05)
      ..lineTo(center.dx - u * 0.15, center.dy + u * 0.03)
      ..close();
    final rightEar = Path()
      ..moveTo(center.dx + u * 0.14, center.dy - u * 0.06)
      ..lineTo(center.dx + u * 0.27, center.dy - u * 0.05)
      ..lineTo(center.dx + u * 0.15, center.dy + u * 0.03)
      ..close();
    canvas.drawPath(leftEar, Paint()..color = Colors.white);
    canvas.drawPath(rightEar, Paint()..color = Colors.white);
    canvas.drawPath(leftEar, line);
    canvas.drawPath(rightEar, line);

    // 2. Curved upward U-shaped horns
    final leftHorn = Path()
      ..moveTo(center.dx - u * 0.11, center.dy - u * 0.12)
      ..quadraticBezierTo(
        center.dx - u * 0.20,
        center.dy - u * 0.14,
        center.dx - u * 0.19,
        center.dy - u * 0.23,
      );
    final rightHorn = Path()
      ..moveTo(center.dx + u * 0.11, center.dy - u * 0.12)
      ..quadraticBezierTo(
        center.dx + u * 0.20,
        center.dy - u * 0.14,
        center.dx + u * 0.19,
        center.dy - u * 0.23,
      );
    canvas.drawPath(leftHorn, line);
    canvas.drawPath(rightHorn, line);

    // 3. Rounded white head
    final head = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + u * 0.02),
        width: u * 0.30,
        height: u * 0.34,
      ),
      Radius.circular(u * 0.14),
    );
    canvas.drawRRect(head, Paint()..color = Colors.white);
    canvas.drawRRect(head, line);

    // 4. Soft pink snout
    final snout = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + u * 0.105),
        width: u * 0.22,
        height: u * 0.125,
      ),
      Radius.circular(u * 0.062),
    );
    canvas.drawRRect(snout, Paint()..color = snoutFill);
    canvas.drawRRect(snout, line);

    // 5. Eyes & nostrils
    final dot = Paint()..color = inkColor;
    canvas.drawCircle(Offset(center.dx - u * 0.065, center.dy - u * 0.025), u * 0.015, dot);
    canvas.drawCircle(Offset(center.dx + u * 0.065, center.dy - u * 0.025), u * 0.015, dot);
    canvas.drawCircle(Offset(center.dx - u * 0.038, center.dy + u * 0.105), u * 0.013, dot);
    canvas.drawCircle(Offset(center.dx + u * 0.038, center.dy + u * 0.105), u * 0.013, dot);
  }

  void _paintBuffaloEmblem(Canvas canvas, Size size, double s, Paint stroke) {
    final center = Offset(size.width / 2, size.height / 2);
    if (showCircularFrame) {
      _paintCircularBadgeFrame(canvas, center, s);
    }

    final u = showCircularFrame ? s : s * 1.45;
    const inkColor = Color(0xFF1B352D);
    const snoutFill = Color(0xFFFADAD8);
    final line = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = (u * 0.030).clamp(1.8, 7.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 1. Thick curved drooping buffalo horns
    final hornPaint = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = (u * 0.042).clamp(2.2, 9.5)
      ..strokeCap = StrokeCap.round;
    final leftHorn = Path()
      ..moveTo(center.dx - u * 0.12, center.dy - u * 0.10)
      ..quadraticBezierTo(
        center.dx - u * 0.25,
        center.dy - u * 0.16,
        center.dx - u * 0.24,
        center.dy + u * 0.02,
      );
    final rightHorn = Path()
      ..moveTo(center.dx + u * 0.12, center.dy - u * 0.10)
      ..quadraticBezierTo(
        center.dx + u * 0.25,
        center.dy - u * 0.16,
        center.dx + u * 0.24,
        center.dy + u * 0.02,
      );
    canvas.drawPath(leftHorn, hornPaint);
    canvas.drawPath(rightHorn, hornPaint);

    // 2. Rounded white head
    final head = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + u * 0.02),
        width: u * 0.30,
        height: u * 0.34,
      ),
      Radius.circular(u * 0.14),
    );
    canvas.drawRRect(head, Paint()..color = Colors.white);
    canvas.drawRRect(head, line);

    // 3. Soft pink snout
    final snout = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + u * 0.105),
        width: u * 0.22,
        height: u * 0.125,
      ),
      Radius.circular(u * 0.062),
    );
    canvas.drawRRect(snout, Paint()..color = snoutFill);
    canvas.drawRRect(snout, line);

    // 4. Eyes & nostrils
    final dot = Paint()..color = inkColor;
    canvas.drawCircle(Offset(center.dx - u * 0.065, center.dy - u * 0.025), u * 0.015, dot);
    canvas.drawCircle(Offset(center.dx + u * 0.065, center.dy - u * 0.025), u * 0.015, dot);
    canvas.drawCircle(Offset(center.dx - u * 0.038, center.dy + u * 0.105), u * 0.013, dot);
    canvas.drawCircle(Offset(center.dx + u * 0.038, center.dy + u * 0.105), u * 0.013, dot);
  }

  void _drawMilkDrop(
    Canvas canvas,
    Offset center,
    double size, {
    required Color fill,
    required Paint stroke,
  }) {
    final path = Path()
      ..moveTo(center.dx, center.dy - size)
      ..quadraticBezierTo(
        center.dx + size * 0.85,
        center.dy + size * 0.15,
        center.dx,
        center.dy + size * 0.72,
      )
      ..quadraticBezierTo(
        center.dx - size * 0.85,
        center.dy + size * 0.15,
        center.dx,
        center.dy - size,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(covariant _DairyIllustrationPainter oldDelegate) =>
      oldDelegate.variant != variant ||
      oldDelegate.showCircularFrame != showCircularFrame;
}

/// Gentle milk-drop pulse indicator for loading and empty states.
/// Respects system reduced-motion settings cleanly.
class YogMilkDropLoader extends StatefulWidget {
  final double size;
  final Color dropColor;

  const YogMilkDropLoader({
    super.key,
    this.size = 44,
    this.dropColor = AppColors.primary,
  });

  @override
  State<YogMilkDropLoader> createState() => _YogMilkDropLoaderState();
}

class _YogMilkDropLoaderState extends State<YogMilkDropLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_controller.value);
        final scale = 0.92 + (0.08 * t);
        return Transform.scale(scale: scale, child: child);
      },
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: AppColors.surfaceVedic,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Icon(
          Icons.water_drop_rounded,
          size: widget.size * 0.52,
          color: widget.dropColor == AppColors.primary
              ? AppColors.secondary
              : widget.dropColor,
        ),
      ),
    );
  }
}

/// Lightweight fade + subtle slide-up entrance animation without delaying taps.
class YogEntrance extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final double offsetY;

  const YogEntrance({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 220),
    this.offsetY = 8,
  });

  @override
  State<YogEntrance> createState() => _YogEntranceState();
}

class _YogEntranceState extends State<YogEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _slide = Tween<Offset>(
      begin: Offset(0, widget.offsetY),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: _opacity.value,
          child: Transform.translate(offset: _slide.value, child: child),
        );
      },
      child: widget.child,
    );
  }
}

/// Subtle tactile press feedback using Listener so child tap detectors work untouched.
class YogTapFeedback extends StatefulWidget {
  final Widget child;
  final bool enabled;

  const YogTapFeedback({
    super.key,
    required this.child,
    this.enabled = true,
  });

  @override
  State<YogTapFeedback> createState() => _YogTapFeedbackState();
}

class _YogTapFeedbackState extends State<YogTapFeedback> {
  bool _pressed = false;

  void _setPressed(bool next) {
    if (!widget.enabled || _pressed == next) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    setState(() => _pressed = next);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
