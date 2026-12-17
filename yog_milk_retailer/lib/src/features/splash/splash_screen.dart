import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Stationary top-to-bottom feathered-blur reveal between two layers.
/// - Both [overLayer] (native splash replica) and [underLayer] (Flutter splash)
///   remain completely stationary at (0, 0).
/// - Uses [ImageFiltered] on [underLayer] and pixel-space [ui.Gradient.linear]
///   on [overLayer] so the feathered reveal travels smoothly from the very top
///   edge to the very bottom edge without negative gradient-stop clamping.
class SplashBlurDissolve extends StatelessWidget {
  final Animation<double> progress;
  final Widget underLayer;
  final Widget overLayer;
  final double feather;
  final double maxBlur;

  const SplashBlurDissolve({
    super.key,
    required this.progress,
    required this.underLayer,
    required this.overLayer,
    this.feather = 0.18,
    this.maxBlur = 16.0,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Stationary bottom layer: starts blurred and sharpens as it is revealed.
        AnimatedBuilder(
          animation: progress,
          child: RepaintBoundary(child: underLayer),
          builder: (context, child) {
            final t = progress.value.clamp(0.0, 1.0);
            final sigma = maxBlur * (1.0 - t);
            return ImageFiltered(
              enabled: sigma > 0.1,
              imageFilter: ui.ImageFilter.blur(
                sigmaX: sigma,
                sigmaY: sigma,
                tileMode: TileMode.clamp,
              ),
              child: child,
            );
          },
        ),

        // Stationary top layer dissolved from top edge to bottom edge.
        AnimatedBuilder(
          animation: progress,
          child: RepaintBoundary(child: overLayer),
          builder: (context, child) {
            final t = progress.value.clamp(0.0, 1.0);
            if (t >= 1.0) return const SizedBox.shrink();

            return ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) {
                final band = bounds.height * feather;
                final top = bounds.top + t * (bounds.height + band) - band;
                return ui.Gradient.linear(
                  Offset(bounds.left, top),
                  Offset(bounds.left, top + band),
                  const [Colors.transparent, Colors.white],
                  const [0.0, 1.0],
                  TileMode.clamp,
                );
              },
              child: child,
            );
          },
        ),
      ],
    );
  }
}

/// Mirrors the Android native splash screen (pure white background + centered YogMilk logo)
/// sized to match Android 12+ `yog_milk_splash_icon_v31` (288x288 dp canvas with centered
/// ~117.25x134.75 dp logo) so the feathered blur dissolve hands off seamlessly.
class _NativeSplashMirror extends StatelessWidget {
  const _NativeSplashMirror();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: Center(
        child: Image.asset(
          'assets/images/yog_milk_logo_transparent.png',
          width: 120.0,
          height: 137.6,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          gaplessPlayback: true,
        ),
      ),
    );
  }
}

/// Reveals [splash] via [SplashBlurDissolve] from the native splash mirror,
/// then reveals [home] after 3 seconds.
class SplashUncover extends StatefulWidget {
  final Widget home;
  final Widget splash;

  const SplashUncover({
    super.key,
    required this.home,
    required this.splash,
  });

  @override
  State<SplashUncover> createState() => _SplashUncoverState();
}

class _SplashUncoverState extends State<SplashUncover>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dissolveCtrl = AnimationController(
    vsync: this,
    value: 0.0,
    duration: const Duration(milliseconds: 1200),
  );

  late final Animation<double> _dissolveProgress = CurvedAnimation(
    parent: _dissolveCtrl,
    curve: Curves.linear,
  );

  bool _done = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Allow the first frame (at progress = 0.0) to be presented after native
      // splash dismissal before advancing from 0.0 -> 1.0.
      await Future<void>.delayed(const Duration(milliseconds: 32));
      if (mounted) {
        _runSplashSequence();
      }
    });
  }

  Future<void> _runSplashSequence() async {
    await _dissolveCtrl.forward(from: 0.0);
    if (!mounted) return;
    await Future.delayed(const Duration(seconds: 3));
    if (mounted) setState(() => _done = true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(
      const AssetImage('assets/images/yog_milk_logo_transparent.png'),
      context,
    );
  }

  @override
  void dispose() {
    _dissolveCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.home,
        if (!_done)
          Positioned.fill(
            child: SplashBlurDissolve(
              progress: _dissolveProgress,
              underLayer: widget.splash,
              overLayer: const _NativeSplashMirror(),
            ),
          ),
      ],
    );
  }
}

/// Custom Flutter Splash Screen displaying the supplied YogMilk splash artwork.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static const String _splashAssetPath = 'assets/images/yog_milk_splash.jpg';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(const AssetImage(_splashAssetPath), context);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          _splashAssetPath,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.cover,
          alignment: Alignment.center,
          filterQuality: FilterQuality.high,
          gaplessPlayback: true,
        ),
        const SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: EdgeInsets.only(bottom: 32),
              child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.8,
                  strokeCap: StrokeCap.round,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    Color(0xFFFC8127),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
