import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Time-of-day sky phases driven strictly by the device's local clock.
enum SkyPhase { night, sunrise, day, sunset }

/// Living, lightweight, battery-friendly animated sky header that transitions
/// smoothly across Night, Sunrise, Day, and Sunset based on local device time.
class YogDynamicSkyHeader extends StatefulWidget {
  final Widget child;

  const YogDynamicSkyHeader({
    super.key,
    required this.child,
  });

  /// Returns whether dark background contrast (white text) is needed.
  static bool isDarkSky(DateTime now) {
    final hour = now.hour + now.minute / 60.0;
    return hour < 5.2 || hour >= 19.8;
  }

  @override
  State<YogDynamicSkyHeader> createState() => _YogDynamicSkyHeaderState();
}

class _YogDynamicSkyHeaderState extends State<YogDynamicSkyHeader>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ambientCtrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  )..repeat();

  Timer? _clockTimer;
  late DateTime _now;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _now = DateTime.now();
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() => _now = DateTime.now());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clockTimer?.cancel();
    _ambientCtrl.dispose();
    super.dispose();
  }

  _SkyPalette _paletteForTime(DateTime now) {
    final h = now.hour + now.minute / 60.0;

    if (h >= 5.0 && h < 8.0) {
      // Early Morning / Sunrise: dark blue -> lavender -> peach & warm orange
      final t = ((h - 5.0) / 3.0).clamp(0.0, 1.0);
      return _SkyPalette(
        phase: SkyPhase.sunrise,
        topColor: Color.lerp(
          const Color(0xFF1F2B5B),
          const Color(0xFFD5E8FA),
          t,
        )!,
        midColor: Color.lerp(
          const Color(0xFFC5B8E8),
          const Color(0xFFFAD2B8),
          t,
        )!,
        bottomColor: Color.lerp(
          const Color(0xFFF8B886),
          const Color(0xFFFFE7C8),
          t,
        )!,
        hillBack: Color.lerp(
          const Color(0xFF7FA876),
          const Color(0xFFA7D991),
          t,
        )!,
        hillFront: Color.lerp(
          const Color(0xFF63945B),
          const Color(0xFF84C671),
          t,
        )!,
        celestialColor: const Color(0xFFFFB74D),
        sunYProgress: 0.78 - (t * 0.24),
        starOpacity: (1.0 - t * 1.4).clamp(0.0, 1.0),
        cloudOpacity: (0.2 + t * 0.6).clamp(0.0, 0.8),
        isNight: false,
      );
    } else if (h >= 8.0 && h < 17.0) {
      // Day Mode: Fresh light sky blue, soft bright sun, subtle clouds, green hill
      return const _SkyPalette(
        phase: SkyPhase.day,
        topColor: Color(0xFFD7EEFF),
        midColor: Color(0xFFE7F5FF),
        bottomColor: Color(0xFFF4FAFF),
        hillBack: Color(0xFFA8DC93),
        hillFront: Color(0xFF84C870),
        celestialColor: Color(0xFFFBC02D),
        sunYProgress: 0.56,
        starOpacity: 0.0,
        cloudOpacity: 0.75,
        isNight: false,
      );
    } else if (h >= 17.0 && h < 20.0) {
      // Evening / Sunset: warm peach, orange, soft pink -> night
      final t = ((h - 17.0) / 3.0).clamp(0.0, 1.0);
      return _SkyPalette(
        phase: SkyPhase.sunset,
        topColor: Color.lerp(
          const Color(0xFFFAD2B8),
          const Color(0xFF1A2952),
          t,
        )!,
        midColor: Color.lerp(
          const Color(0xFFF7A97E),
          const Color(0xFF4A3B6B),
          t,
        )!,
        bottomColor: Color.lerp(
          const Color(0xFFF5B7C5),
          const Color(0xFF2B3560),
          t,
        )!,
        hillBack: Color.lerp(
          const Color(0xFF7FB36F),
          const Color(0xFF2C4D46),
          t,
        )!,
        hillFront: Color.lerp(
          const Color(0xFF5D9652),
          const Color(0xFF1F3B36),
          t,
        )!,
        celestialColor: const Color(0xFFFF8A50),
        sunYProgress: 0.62 + (t * 0.25),
        starOpacity: ((t - 0.5) * 2.0).clamp(0.0, 0.9),
        cloudOpacity: (0.6 - t * 0.5).clamp(0.0, 0.6),
        isNight: t > 0.7,
      );
    } else {
      // Night Mode: Deep navy & dark blue sky, subtle stars, moon
      return const _SkyPalette(
        phase: SkyPhase.night,
        topColor: Color(0xFF0E1D3D),
        midColor: Color(0xFF173060),
        bottomColor: Color(0xFF23427A),
        hillBack: Color(0xFF274A45),
        hillFront: Color(0xFF1B3633),
        celestialColor: Color(0xFFFFF3C4),
        sunYProgress: 0.54,
        starOpacity: 0.9,
        cloudOpacity: 0.0,
        isNight: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = _paletteForTime(_now);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            palette.topColor,
            palette.midColor,
            palette.bottomColor,
          ],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _ambientCtrl,
                builder: (context, _) {
                  return CustomPaint(
                    painter: _SkyScenePainter(
                      palette: palette,
                      animValue: _ambientCtrl.value,
                    ),
                  );
                },
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _SkyPalette {
  final SkyPhase phase;
  final Color topColor;
  final Color midColor;
  final Color bottomColor;
  final Color hillBack;
  final Color hillFront;
  final Color celestialColor;
  final double sunYProgress;
  final double starOpacity;
  final double cloudOpacity;
  final bool isNight;

  const _SkyPalette({
    required this.phase,
    required this.topColor,
    required this.midColor,
    required this.bottomColor,
    required this.hillBack,
    required this.hillFront,
    required this.celestialColor,
    required this.sunYProgress,
    required this.starOpacity,
    required this.cloudOpacity,
    required this.isNight,
  });
}

class _SkyScenePainter extends CustomPainter {
  final _SkyPalette palette;
  final double animValue;

  const _SkyScenePainter({
    required this.palette,
    required this.animValue,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Stars (Night / Dawn / Dusk)
    if (palette.starOpacity > 0.02) {
      const stars = [
        Offset(0.12, 0.22),
        Offset(0.28, 0.14),
        Offset(0.45, 0.26),
        Offset(0.62, 0.16),
        Offset(0.76, 0.28),
        Offset(0.18, 0.44),
        Offset(0.54, 0.40),
        Offset(0.91, 0.20),
      ];
      for (var i = 0; i < stars.length; i++) {
        final twinkle = 0.55 +
            0.45 * math.sin((animValue * math.pi * 2) + i * 1.1);
        canvas.drawCircle(
          Offset(w * stars[i].dx, h * stars[i].dy),
          i.isEven ? 1.6 : 1.1,
          Paint()
            ..color = Colors.white
                .withValues(alpha: palette.starOpacity * twinkle),
        );
      }
    }

    // 2. Subtle drifting clouds (Day / Sunrise / Sunset)
    if (palette.cloudOpacity > 0.02) {
      final drift1 = (w * 0.14) + ((animValue * w * 0.18) % (w * 0.22));
      final drift2 = (w * 0.55) - ((animValue * w * 0.12) % (w * 0.18));
      _drawCloud(
        canvas,
        Offset(drift1, h * 0.42),
        22,
        Colors.white.withValues(alpha: palette.cloudOpacity * 0.65),
      );
      _drawCloud(
        canvas,
        Offset(drift2, h * 0.30),
        16,
        Colors.white.withValues(alpha: palette.cloudOpacity * 0.5),
      );
    }

    // 3. Sun or Moon
    final celestialCenter = Offset(w * 0.85, h * palette.sunYProgress);
    if (palette.isNight) {
      // Soft moonlight halo + crescent moon
      canvas.drawCircle(
        celestialCenter,
        18,
        Paint()..color = palette.celestialColor.withValues(alpha: 0.14),
      );
      canvas.drawCircle(
        celestialCenter,
        11,
        Paint()..color = palette.celestialColor,
      );
      canvas.drawCircle(
        Offset(celestialCenter.dx + 4.5, celestialCenter.dy - 3.0),
        9.5,
        Paint()..color = palette.midColor,
      );
    } else {
      final pulse = 1.0 + 0.06 * math.sin(animValue * math.pi * 2);
      canvas.drawCircle(
        celestialCenter,
        19 * pulse,
        Paint()..color = palette.celestialColor.withValues(alpha: 0.22),
      );
      canvas.drawCircle(
        celestialCenter,
        12.5,
        Paint()..color = palette.celestialColor,
      );
    }

    // 4. Green curved landscape hills at the bottom
    final backHill = Path()
      ..moveTo(0, h * 0.86)
      ..quadraticBezierTo(w * 0.30, h * 0.72, w * 0.64, h * 0.88)
      ..quadraticBezierTo(w * 0.84, h * 0.96, w, h * 0.82)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(backHill, Paint()..color = palette.hillBack);

    final frontHill = Path()
      ..moveTo(0, h * 0.92)
      ..quadraticBezierTo(w * 0.26, h * 0.80, w * 0.56, h * 0.93)
      ..quadraticBezierTo(w * 0.82, h * 1.02, w, h * 0.88)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(frontHill, Paint()..color = palette.hillFront);

    // Clean rounded off-white floor edge blending into the Home page body
    final pageCut = Path()
      ..moveTo(0, h * 0.96)
      ..quadraticBezierTo(w * 0.5, h * 0.90, w, h * 0.96)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(pageCut, Paint()..color = const Color(0xFFF6F9F4));
  }

  void _drawCloud(Canvas canvas, Offset center, double r, Color color) {
    final paint = Paint()..color = color;
    canvas.drawCircle(center, r * 0.62, paint);
    canvas.drawCircle(Offset(center.dx - r * 0.55, center.dy + 3), r * 0.45, paint);
    canvas.drawCircle(Offset(center.dx + r * 0.58, center.dy + 3), r * 0.48, paint);
  }

  @override
  bool shouldRepaint(covariant _SkyScenePainter oldDelegate) =>
      oldDelegate.animValue != animValue ||
      oldDelegate.palette.phase != palette.phase;
}
