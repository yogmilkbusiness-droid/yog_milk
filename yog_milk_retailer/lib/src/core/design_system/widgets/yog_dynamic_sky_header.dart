import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Time-of-day sky phases driven strictly by the device's local clock.
enum SkyPhase { night, sunrise, day, sunset }

/// Natural activities performed by the meadow cow.
enum _CowActivity { grazing, sleeping, walking, lookingAround, chewing }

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
  Timer? _cowTimer;
  late DateTime _now;
  final math.Random _rng = math.Random();
  _CowActivity _prevActivity = _CowActivity.grazing;
  _CowActivity _activity = _CowActivity.grazing;
  DateTime _activityChangedAt = DateTime.now();
  double _prevWalkX = 0.0;
  double _targetWalkX = 0.0;
  bool _facingRight = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _now = DateTime.now();
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _scheduleNextCowActivity();
  }

  void _scheduleNextCowActivity() {
    final delaySec = 5 + _rng.nextInt(4); // 5-8s per natural activity
    _cowTimer = Timer(Duration(seconds: delaySec), () {
      if (!mounted) return;
      final options = _CowActivity.values
          .where((a) => a != _activity)
          .toList();
      final next = options[_rng.nextInt(options.length)];
      final now = DateTime.now();
      final currentWalkX = _currentWalkX(now);
      double nextWalkX = currentWalkX;
      bool nextFacingRight = _facingRight;
      if (next == _CowActivity.walking) {
        nextWalkX = -22.0 + _rng.nextDouble() * 34.0;
        if ((nextWalkX - currentWalkX).abs() < 8.0) {
          nextWalkX = currentWalkX > 0 ? -18.0 : 10.0;
        }
        nextFacingRight = nextWalkX > currentWalkX;
      }
      setState(() {
        _prevActivity = _activity;
        _activity = next;
        _activityChangedAt = now;
        _prevWalkX = currentWalkX;
        _targetWalkX = nextWalkX;
        _facingRight = nextFacingRight;
      });
      _scheduleNextCowActivity();
    });
  }

  double _currentWalkX(DateTime at) {
    if (_activity != _CowActivity.walking) return _targetWalkX;
    final elapsedMs = at.difference(_activityChangedAt).inMilliseconds;
    final t = Curves.easeInOut.transform((elapsedMs / 4200.0).clamp(0.0, 1.0));
    return _prevWalkX + (_targetWalkX - _prevWalkX) * t;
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
    _cowTimer?.cancel();
    _ambientCtrl.dispose();
    super.dispose();
  }

  _SkyPalette _paletteForTime(DateTime now) {
    final h = now.hour + now.minute / 60.0;

    if (h >= 5.0 && h < 8.0) {
      // Early Morning / Sunrise: twilight indigo -> soft rose-lavender -> warm golden-peach
      final t = ((h - 5.0) / 3.0).clamp(0.0, 1.0);
      return _SkyPalette(
        phase: SkyPhase.sunrise,
        topColor: Color.lerp(
          const Color(0xFF1A2654),
          const Color(0xFFC4E3FC),
          t,
        )!,
        midColor: Color.lerp(
          const Color(0xFFCF9FD8),
          const Color(0xFFFCD2B4),
          t,
        )!,
        bottomColor: Color.lerp(
          const Color(0xFFF9A978),
          const Color(0xFFFFE6C2),
          t,
        )!,
        hillBack: Color.lerp(
          const Color(0xFF6B9968),
          const Color(0xFFA2D88B),
          t,
        )!,
        hillFront: Color.lerp(
          const Color(0xFF4F8250),
          const Color(0xFF7CC168),
          t,
        )!,
        celestialColor: const Color(0xFFFFB74D),
        sunYProgress: 0.78 - (t * 0.24),
        starOpacity: (1.0 - t * 1.4).clamp(0.0, 1.0),
        cloudOpacity: (0.25 + t * 0.6).clamp(0.0, 0.85),
        isNight: false,
      );
    } else if (h >= 8.0 && h < 17.0) {
      // Day / Afternoon: bright fresh sky blue, sun arcing smoothly, lush green hills
      final dayT = ((h - 8.0) / 9.0).clamp(0.0, 1.0);
      final sunArc = 0.56 - (0.08 * math.sin(dayT * math.pi));
      return _SkyPalette(
        phase: SkyPhase.day,
        topColor: Color.lerp(
          const Color(0xFFBFE3FF),
          const Color(0xFFD6ECFF),
          dayT,
        )!,
        midColor: const Color(0xFFDDF1FF),
        bottomColor: const Color(0xFFF1F9FF),
        hillBack: const Color(0xFFA3DB8D),
        hillFront: const Color(0xFF79C267),
        celestialColor: const Color(0xFFFBC02D),
        sunYProgress: sunArc,
        starOpacity: 0.0,
        cloudOpacity: 0.8,
        isNight: false,
      );
    } else if (h >= 17.0 && h < 20.0) {
      // Evening / Sunset: warm peach, coral-orange, soft pink -> twilight navy
      final t = ((h - 17.0) / 3.0).clamp(0.0, 1.0);
      return _SkyPalette(
        phase: SkyPhase.sunset,
        topColor: Color.lerp(
          const Color(0xFFFFD5A5),
          const Color(0xFF132248),
          t,
        )!,
        midColor: Color.lerp(
          const Color(0xFFF89B74),
          const Color(0xFF423466),
          t,
        )!,
        bottomColor: Color.lerp(
          const Color(0xFFEE98B0),
          const Color(0xFF212E59),
          t,
        )!,
        hillBack: Color.lerp(
          const Color(0xFF76AD65),
          const Color(0xFF264741),
          t,
        )!,
        hillFront: Color.lerp(
          const Color(0xFF538E49),
          const Color(0xFF193430),
          t,
        )!,
        celestialColor: const Color(0xFFFF7A45),
        sunYProgress: 0.58 + (t * 0.28),
        starOpacity: ((t - 0.45) * 1.9).clamp(0.0, 0.9),
        cloudOpacity: (0.65 - t * 0.55).clamp(0.0, 0.65),
        isNight: t > 0.72,
      );
    } else {
      // Night Mode: Deep midnight navy sky, glowing moon & twinkling stars
      return const _SkyPalette(
        phase: SkyPhase.night,
        topColor: Color(0xFF0A1633),
        midColor: Color(0xFF132957),
        bottomColor: Color(0xFF1E3D78),
        hillBack: Color(0xFF22443F),
        hillFront: Color(0xFF18332F),
        celestialColor: Color(0xFFFFF3C4),
        sunYProgress: 0.52,
        starOpacity: 0.95,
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
                  final now = DateTime.now();
                  final blend = Curves.easeInOut.transform(
                    (now.difference(_activityChangedAt).inMilliseconds / 950.0)
                        .clamp(0.0, 1.0),
                  );
                  return CustomPaint(
                    painter: _SkyScenePainter(
                      palette: palette,
                      animValue: _ambientCtrl.value,
                      prevActivity: _prevActivity,
                      activity: _activity,
                      activityBlend: blend,
                      walkX: _currentWalkX(now),
                      facingRight: _facingRight,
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
  final _CowActivity prevActivity;
  final _CowActivity activity;
  final double activityBlend;
  final double walkX;
  final bool facingRight;

  const _SkyScenePainter({
    required this.palette,
    required this.animValue,
    required this.prevActivity,
    required this.activity,
    required this.activityBlend,
    required this.walkX,
    required this.facingRight,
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

    // 4. Complete rolling green landscape extending fully left-to-right
    final backHill = Path()
      ..moveTo(0, h * 0.84)
      ..cubicTo(w * 0.24, h * 0.72, w * 0.46, h * 0.87, w * 0.68, h * 0.82)
      ..cubicTo(w * 0.84, h * 0.78, w * 0.94, h * 0.83, w, h * 0.80)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(backHill, Paint()..color = palette.hillBack);

    final frontHill = Path()
      ..moveTo(0, h * 0.90)
      ..cubicTo(w * 0.22, h * 0.82, w * 0.48, h * 0.94, w * 0.74, h * 0.86)
      ..cubicTo(w * 0.88, h * 0.82, w * 0.95, h * 0.87, w, h * 0.86)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(frontHill, Paint()..color = palette.hillFront);

    // 5. Small 3D-cartoon Holstein dairy cow performing natural activities
    _drawGrazingCow(
      canvas,
      Offset(w * 0.72 + walkX, h * 0.855),
      animValue,
      isNight: palette.isNight,
    );

    // 6. Smooth, uninterrupted wavy bottom edge blending into the Home page body
    final pageCut = Path()
      ..moveTo(0, h * 0.955)
      ..cubicTo(w * 0.28, h * 0.99, w * 0.68, h * 0.925, w, h * 0.96)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(pageCut, Paint()..color = const Color(0xFFF6F9F4));
  }

  double _poseValue(_CowActivity a, String key, double t) {
    switch (key) {
      case 'drop':
        return a == _CowActivity.sleeping ? 6.2 : 0.0;
      case 'sleep':
        return a == _CowActivity.sleeping ? 1.0 : 0.0;
      case 'pitch':
        switch (a) {
          case _CowActivity.grazing:
            return -0.55 + math.sin(t * math.pi * 4) * 0.09;
          case _CowActivity.sleeping:
            return -0.18 + math.sin(t * math.pi * 2) * 0.02;
          case _CowActivity.walking:
            return -0.06 + math.sin(t * math.pi * 10) * 0.03;
          case _CowActivity.lookingAround:
            return 0.14 + math.sin(t * math.pi * 4) * 0.05;
          case _CowActivity.chewing:
            return -0.10;
        }
      case 'headY':
        switch (a) {
          case _CowActivity.grazing:
            return 4.8 + math.sin(t * math.pi * 4) * 1.4;
          case _CowActivity.sleeping:
            return 4.2 + math.sin(t * math.pi * 2) * 0.3;
          case _CowActivity.walking:
            return -1.0 + math.sin(t * math.pi * 10).abs() * 0.7;
          case _CowActivity.lookingAround:
            return -3.2;
          case _CowActivity.chewing:
            return -1.2;
        }
      case 'chew':
        if (a == _CowActivity.chewing) {
          return math.sin(t * math.pi * 20).abs();
        }
        if (a == _CowActivity.grazing) {
          return math.sin(t * math.pi * 16).abs() * 0.65;
        }
        return 0.0;
      case 'walk':
        return a == _CowActivity.walking ? math.sin(t * math.pi * 14) : 0.0;
      case 'look':
        return a == _CowActivity.lookingAround
            ? math.sin(t * math.pi * 4) * 0.16
            : 0.0;
      case 'ear':
        return a == _CowActivity.lookingAround
            ? math.sin(t * math.pi * 12) * 0.18
            : math.sin(t * math.pi * 4) * 0.03;
      default:
        return 0.0;
    }
  }

  double _lerpPose(String key) {
    final a = _poseValue(prevActivity, key, animValue);
    final b = _poseValue(activity, key, animValue);
    return a + (b - a) * activityBlend;
  }

  void _drawGrazingCow(
    Canvas canvas,
    Offset pos,
    double animValue, {
    required bool isNight,
  }) {
    final bodyDrop = _lerpPose('drop');
    final sleepAmt = _lerpPose('sleep');
    final headPitch = _lerpPose('pitch');
    final headOffsetY = _lerpPose('headY');
    final chew = _lerpPose('chew');
    final walkCycle = _lerpPose('walk');
    final lookAngle = _lerpPose('look');
    final earTwitch = _lerpPose('ear');

    // Occasional natural tail swish (active burst for ~35% of cycle)
    final tailGate = math.max(0.0, math.sin(animValue * math.pi * 2));
    final tailSwing = math.sin(animValue * math.pi * 10) * 2.8 * tailGate;
    final breath = math.sin(animValue * math.pi * 4) * (0.35 + sleepAmt * 0.25);

    final whiteTop = isNight ? const Color(0xFFE2E8F0) : const Color(0xFFFFFFFF);
    final whiteShade = isNight ? const Color(0xFFB8C4CE) : const Color(0xFFDDE5ED);
    final farLegColor = isNight ? const Color(0xFF9FB0BE) : const Color(0xFFD2DCE6);
    final patchColor = isNight ? const Color(0xFF1E293B) : const Color(0xFF232934);
    final hoofColor = const Color(0xFF262D38);
    final hornColor = isNight ? const Color(0xFFD6C8A5) : const Color(0xFFF5E6C4);
    final muzzleTop = isNight ? const Color(0xFFE5A5A8) : const Color(0xFFFBC7C9);
    final muzzleBottom = isNight ? const Color(0xFFC97B80) : const Color(0xFFF0989C);
    final grassColor = isNight ? const Color(0xFF2A5B4F) : const Color(0xFF4C9640);
    final outline = Paint()
      ..color = const Color(0xFF1F2937).withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Ground shadow beneath hooves (wider when resting on grass)
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(pos.dx - 1, pos.dy + 12.5),
        width: 32 + sleepAmt * 4,
        height: 5.5 + sleepAmt * 1.2,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.14),
    );

    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    if (facingRight) {
      canvas.scale(-1.0, 1.0);
    }

    // Helper for tapered 3D leg + dark hoof (smoothly folds when sleeping or steps when walking)
    void drawLeg(double x, double topY, double bottomY, double topW, Color col, double stepAngle) {
      final standLen = (bottomY - topY) * (1.0 - sleepAmt * 0.78);
      canvas.save();
      canvas.translate(x, topY + bodyDrop);
      canvas.rotate(stepAngle * (1.0 - sleepAmt) + sleepAmt * 0.45);
      final legPath = Path()
        ..moveTo(-topW / 2, 0)
        ..lineTo(topW / 2, 0)
        ..lineTo(1.5, standLen - 2.0)
        ..lineTo(-1.5, standLen - 2.0)
        ..close();
      canvas.drawPath(legPath, Paint()..color = col);
      canvas.drawPath(legPath, outline);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(-1.8, standLen - 2.2, 1.8, standLen),
          const Radius.circular(1.0),
        ),
        Paint()..color = hoofColor,
      );
      canvas.restore();
    }

    final bodyY = bodyDrop + breath;

    // 1. Far-side legs (darker for 3D depth)
    drawLeg(-5.5, 2.5, 12.0, 4.0, farLegColor, walkCycle * 0.28);
    drawLeg(8.5, 2.0, 12.0, 4.4, farLegColor, -walkCycle * 0.28);

    // 2. Subtle pink udder between hind legs
    if (sleepAmt < 0.85) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(6.0, 4.8 + bodyY), width: 6.2, height: 4.0),
        Paint()..color = muzzleTop.withValues(alpha: 1.0 - sleepAmt),
      );
    }

    // 3. Tail with black tuft swaying occasionally
    final tailPath = Path()
      ..moveTo(12.5, -5.5 + bodyY)
      ..quadraticBezierTo(
        16.5,
        -2.0 + bodyY,
        15.2 + tailSwing,
        4.5 + bodyY * 0.7,
      );
    canvas.drawPath(
      tailPath,
      Paint()
        ..color = whiteShade
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(15.2 + tailSwing, 5.6 + bodyY * 0.7),
        width: 2.6,
        height: 3.8,
      ),
      Paint()..color = patchColor,
    );

    // 4. Broad, rounded bovine barrel body with 3D shading
    final bodyPath = Path()
      ..moveTo(-10.5, -5.5 + bodyY)
      ..cubicTo(-6.0, -9.8 + bodyY, 7.0, -9.5 + bodyY, 12.5, -6.2 + bodyY)
      ..cubicTo(14.5, -2.0 + bodyY, 13.5, 4.2 + bodyY, 8.0, 5.2 + bodyY)
      ..cubicTo(2.0, 6.4 + bodyY, -6.0, 6.0 + bodyY, -10.0, 3.2 + bodyY)
      ..cubicTo(-12.2, 0.5 + bodyY, -12.0, -3.5 + bodyY, -10.5, -5.5 + bodyY)
      ..close();

    final bodyBounds = bodyPath.getBounds();
    canvas.drawPath(
      bodyPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [whiteTop, whiteTop, whiteShade],
          stops: const [0.0, 0.58, 1.0],
        ).createShader(bodyBounds),
    );

    // Natural Holstein black patches clipped inside body
    canvas.save();
    canvas.clipPath(bodyPath);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(1.0, -5.8 + bodyY), width: 10.5, height: 8.5),
      Paint()..color = patchColor,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(10.8, -1.5 + bodyY), width: 7.2, height: 7.5),
      Paint()..color = patchColor,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(-7.0, -1.0 + bodyY), width: 5.2, height: 5.8),
      Paint()..color = patchColor,
    );
    canvas.restore();
    canvas.drawPath(bodyPath, outline);

    // 5. Near-side sturdy front & hind legs
    drawLeg(-8.2, 2.2, 12.5, 4.4, whiteTop, -walkCycle * 0.28);
    drawLeg(10.8, 1.5, 12.5, 5.0, whiteTop, walkCycle * 0.28);

    // 6. Grass tuft right in front of the cow (sways when grazing)
    final grassSway = activity == _CowActivity.grazing
        ? math.sin(animValue * math.pi * 4) * 0.8 + chew * 0.5
        : 0.0;
    final grassPaint = Paint()
      ..color = grassColor
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(-19.0, 12.8), Offset(-21.2 + grassSway, 7.2), grassPaint);
    canvas.drawLine(const Offset(-17.5, 12.8), Offset(-17.8 - grassSway * 0.5, 6.5), grassPaint);
    canvas.drawLine(const Offset(-16.0, 12.8), Offset(-14.5 + grassSway, 7.8), grassPaint);

    // 7. Smoothly animated neck & head
    final headCx = -16.2;
    final headCy = headOffsetY + bodyY * 0.85;

    final neckPath = Path()
      ..moveTo(-9.8, -5.2 + bodyY)
      ..quadraticBezierTo(-13.8, -3.5 + bodyY, headCx + 2.0, headCy - 3.8)
      ..lineTo(headCx + 3.5, headCy + 2.2)
      ..quadraticBezierTo(-12.5, 4.5 + bodyY, -9.5, 3.0 + bodyY)
      ..close();
    canvas.drawPath(
      neckPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [whiteTop, whiteShade],
        ).createShader(neckPath.getBounds()),
    );
    canvas.drawPath(neckPath, outline);

    canvas.save();
    canvas.translate(headCx, headCy);
    canvas.rotate(headPitch + lookAngle);

    // Curved cream horns
    final hornPaint = Paint()
      ..color = hornColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(-2.5, -4.5)
        ..quadraticBezierTo(-4.8, -7.8, -2.6, -9.0),
      hornPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(2.5, -4.5)
        ..quadraticBezierTo(4.8, -7.8, 2.6, -9.0),
      hornPaint,
    );

    // Perky ears with subtle ear wiggle
    canvas.save();
    canvas.translate(-3.5, -3.0);
    canvas.rotate(-earTwitch);
    final leftEar = Path()
      ..moveTo(0, -0.5)
      ..quadraticBezierTo(-5.3, -1.8, -4.5, 1.8)
      ..quadraticBezierTo(-2.0, 2.5, -0.3, 1.5)
      ..close();
    canvas.drawPath(leftEar, Paint()..color = whiteShade);
    canvas.drawPath(leftEar, outline);
    canvas.restore();

    canvas.save();
    canvas.translate(3.5, -3.0);
    canvas.rotate(earTwitch);
    final rightEar = Path()
      ..moveTo(0, -0.5)
      ..quadraticBezierTo(5.3, -1.8, 4.5, 1.8)
      ..quadraticBezierTo(2.0, 2.5, 0.3, 1.5)
      ..close();
    canvas.drawPath(rightEar, Paint()..color = patchColor);
    canvas.drawPath(rightEar, outline);
    canvas.restore();

    // Broad cow face
    final facePath = Path()
      ..moveTo(-4.2, -4.8)
      ..quadraticBezierTo(0.0, -6.2, 4.2, -4.8)
      ..cubicTo(5.5, -1.8, 4.8, 2.5, 3.2, 4.5)
      ..lineTo(-3.2, 4.5)
      ..cubicTo(-4.8, 2.5, -5.5, -1.8, -4.2, -4.8)
      ..close();
    canvas.drawPath(
      facePath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [whiteTop, whiteShade],
        ).createShader(facePath.getBounds()),
    );
    canvas.save();
    canvas.clipPath(facePath);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(2.6, -2.0), width: 5.5, height: 6.2),
      Paint()..color = patchColor,
    );
    canvas.restore();
    canvas.drawPath(facePath, outline);

    // Eyes (peacefully closed when sleeping, expressive with glint when awake)
    if (sleepAmt > 0.55) {
      final closedEye = Paint()
        ..color = const Color(0xFF1F2937)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCenter(center: const Offset(-2.1, -1.2), width: 2.6, height: 1.6),
        0.2,
        math.pi - 0.4,
        false,
        closedEye,
      );
      canvas.drawArc(
        Rect.fromCenter(center: const Offset(2.1, -1.2), width: 2.6, height: 1.6),
        0.2,
        math.pi - 0.4,
        false,
        closedEye,
      );
    } else {
      canvas.drawCircle(const Offset(-2.1, -1.2), 1.15, Paint()..color = const Color(0xFF111827));
      canvas.drawCircle(const Offset(-2.4, -1.5), 0.4, Paint()..color = Colors.white);
      canvas.drawCircle(const Offset(2.1, -1.2), 1.15, Paint()..color = const Color(0xFF111827));
      canvas.drawCircle(const Offset(1.8, -1.5), 0.4, Paint()..color = Colors.white);
    }

    // Broad pink muzzle with chewing jaw motion
    final jawOpen = chew * 0.75;
    final muzzleRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, 4.2 + jawOpen * 0.4), width: 8.6, height: 5.2 + jawOpen),
      const Radius.circular(2.8),
    );
    canvas.drawRRect(
      muzzleRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [muzzleTop, muzzleBottom],
        ).createShader(muzzleRect.outerRect),
    );
    canvas.drawRRect(muzzleRect, outline);
    canvas.drawCircle(Offset(-1.7, 3.8 + jawOpen * 0.3), 0.75, Paint()..color = const Color(0xFF7A3E43));
    canvas.drawCircle(Offset(1.7, 3.8 + jawOpen * 0.3), 0.75, Paint()..color = const Color(0xFF7A3E43));

    canvas.restore();
    canvas.restore();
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
      oldDelegate.palette.phase != palette.phase ||
      oldDelegate.activity != activity ||
      oldDelegate.activityBlend != activityBlend ||
      oldDelegate.walkX != walkX;
}
