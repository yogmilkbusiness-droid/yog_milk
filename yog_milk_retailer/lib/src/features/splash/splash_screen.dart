import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/mock_engine/auth_controller.dart';

/// Custom Flutter Splash Screen displaying the supplied YogMilk splash artwork.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const String _splashAssetPath = 'assets/images/yog_milk_splash.jpg';

  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  bool _hasStartedFade = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    _fadeAnimation = CurvedAnimation(parent: _controller, curve: Curves.easeIn);

    // Exact 2-second custom Flutter splash + wait for live Supabase session restore if in flight
    Future.delayed(const Duration(milliseconds: 2000), () async {
      var waitedMs = 0;
      while (mounted &&
          ref.read(authControllerProvider).isLoading &&
          waitedMs < 4000) {
        await Future.delayed(const Duration(milliseconds: 100));
        waitedMs += 100;
      }
      if (!mounted) return;
      final auth = ref.read(authControllerProvider);
      try {
        if (auth.isAuthenticated || auth.isWaitingApproval) {
          context.go('/home');
        } else if (auth.isOnHold) {
          context.go('/account-status');
        } else if (auth.needsRegistration) {
          context.go('/complete-profile');
        } else {
          context.go('/onboarding');
        }
      } catch (_) {
        // Safe fallback when running in isolated test without router
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hasStartedFade) {
      _hasStartedFade = true;
      precacheImage(const AssetImage(_splashAssetPath), context).whenComplete(() {
        if (mounted && !_controller.isAnimating && _controller.isDismissed) {
          _controller.forward();
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: SizedBox.expand(
          child: Image.asset(
            _splashAssetPath,
            width: double.infinity,
            height: double.infinity,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            gaplessPlayback: true,
          ),
        ),
      ),
    );
  }
}
