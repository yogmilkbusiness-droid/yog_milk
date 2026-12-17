import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/design_system/tokens/app_colors.dart';
import '../../core/design_system/tokens/app_radius.dart';
import '../../core/design_system/tokens/app_spacing.dart';
import '../../core/design_system/tokens/app_typography.dart';
import '../../core/design_system/widgets/yog_button.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/localization/locale_controller.dart';

class OnboardingSlide {
  final String title;
  final String description;
  final String imagePath;
  final double imageScale;

  const OnboardingSlide({
    required this.title,
    required this.description,
    required this.imagePath,
    this.imageScale = 1.0,
  });
}

/// 3-Slide Onboarding Carousel matching Stitch: yog_milk_welcome_carousel.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  final List<OnboardingSlide> _slides = const [
    OnboardingSlide(
      title: 'Pure Dairy Direct from Certified Farms',
      description:
          'A2 Gir Cow & Buffalo milk cold-transported from Satara and Kolhapur. 100% pure, farm-fresh milk with consistent daily fat and SNF testing.',
      imagePath: 'assets/images/onboarding_farm_purity.jpg',
      imageScale: 1.0,
    ),
    OnboardingSlide(
      title: 'Guaranteed Morning Booth Dispatch',
      description:
          'Place orders during our automated daily ordering window (07:00 to 17:00 IST). Refrigerated routes arrive at your shop before 06:00 AM.',
      imagePath: 'assets/images/onboarding_booth_dispatch.jpg',
      imageScale: 1.0,
    ),
    OnboardingSlide(
      title: 'Transparent Crate Rates & Farm Bills',
      description:
          'Wholesale pricing with clear crate economics. Download compliant non-GST commercial invoices directly to your phone for seamless bookkeeping.',
      imagePath: 'assets/images/onboarding_crate_bills.jpg',
      imageScale: 1.0,
    ),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final slide in _slides) {
      precacheImage(AssetImage(slide.imagePath), context);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(localeControllerProvider);
    final l10n = AppLocalizations.of(context);
    final localizedSlides = _slides
        .map(
          (s) => OnboardingSlide(
            title: l10n.tr(s.title),
            description: l10n.tr(s.description),
            imagePath: s.imagePath,
            imageScale: s.imageScale,
          ),
        )
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          _buildLanguagePill(currentLocale),
          const SizedBox(width: AppSpacing.base),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // PageView Slider
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: localizedSlides.length,
                onPageChanged: (idx) => setState(() => _currentIndex = idx),
                itemBuilder: (context, index) {
                  final slide = localizedSlides[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xl,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Hero Illustration (feathered radial blend into lavender background, no circular frame)
                        SizedBox(
                          width: 240,
                          height: 240,
                          child: ShaderMask(
                            blendMode: BlendMode.dstIn,
                            shaderCallback: (bounds) => const RadialGradient(
                              center: Alignment.center,
                              radius: 0.50,
                              colors: [
                                Colors.white,
                                Colors.white,
                                Colors.transparent,
                              ],
                              stops: [0.0, 0.62, 1.0],
                            ).createShader(bounds),
                            child: Image.asset(
                              slide.imagePath,
                              width: 240,
                              height: 240,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high,
                              gaplessPlayback: true,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),

                        // Title
                        Text(
                          slide.title,
                          textAlign: TextAlign.center,
                          style: AppTypography.displaySmall.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),

                        // Description
                        Text(
                          slide.description,
                          textAlign: TextAlign.center,
                          style: AppTypography.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // Pagination Dots
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_slides.length, (idx) {
                final isSelected = idx == _currentIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: isSelected ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.borderOutline,
                    borderRadius: AppRadius.radiusPill,
                  ),
                );
              }),
            ),
            const SizedBox(height: AppSpacing.xl),

            // Bottom Action CTAs
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
              child: Column(
                children: [
                  YogButton(
                    label: _currentIndex == _slides.length - 1
                        ? l10n.tr('Get Started')
                        : l10n.continueBtn,
                    onPressed: () {
                      if (_currentIndex < _slides.length - 1) {
                        _pageController.nextPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                        );
                      } else {
                        context.go('/welcome');
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  YogButton.text(
                    label: l10n.tr('Already a Registered Retailer? Sign In'),
                    onPressed: () => context.go('/welcome'),
                  ),
                  const SizedBox(height: AppSpacing.base),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguagePill(Locale currentLocale) {
    return PopupMenuButton<String>(
      icon: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: AppRadius.radiusPill,
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.language, size: 16, color: AppColors.primary),
            const SizedBox(width: 4),
            Text(
              currentLocale.languageCode.toUpperCase(),
              style: AppTypography.labelSmall.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
      onSelected: (code) {
        ref.read(localeControllerProvider.notifier).setLanguageCode(code);
      },
      itemBuilder: (context) => const [
        PopupMenuItem(value: 'en', child: Text('English')),
        PopupMenuItem(value: 'hi', child: Text('हिंदी (Hindi)')),
        PopupMenuItem(value: 'mr', child: Text('मराठी (Marathi)')),
      ],
    );
  }
}
