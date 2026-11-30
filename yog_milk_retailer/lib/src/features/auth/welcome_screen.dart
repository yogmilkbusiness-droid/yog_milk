import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/design_system/tokens/app_colors.dart';
import '../../core/design_system/tokens/app_radius.dart';
import '../../core/design_system/tokens/app_spacing.dart';
import '../../core/design_system/tokens/app_typography.dart';
import '../../core/design_system/widgets/yog_button.dart';
import '../../core/design_system/widgets/yog_text_field.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/localization/locale_controller.dart';
import '../../core/mock_engine/auth_controller.dart';
import '../../core/mock_engine/mock_auth_repository.dart';
import 'mock_phone_scenarios_sheet.dart';

/// Screen 1: Phone Number Login (Phase 4 Mock Phone + OTP Auth).
/// Replaces legacy Google Sign-In UI with Indian mobile number verification.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final TextEditingController _phoneController = TextEditingController();
  String _countryCode = '+91';
  String? _phoneError;

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  String get _cleanDigits =>
      _phoneController.text.replaceAll(RegExp(r'\D'), '');

  bool get _isValidInput =>
      _countryCode == '+91'
          ? MockAuthRepository.isValidIndianMobile(_cleanDigits)
          : _cleanDigits.length >= 8;

  Future<void> _handleContinue() async {
    final l10n = AppLocalizations.of(context);
    if (!_isValidInput) {
      setState(() => _phoneError = l10n.invalidMobileError);
      return;
    }
    setState(() => _phoneError = null);

    final ok = await ref.read(authControllerProvider.notifier).requestOtp(
          countryCode: _countryCode,
          nationalNumber: _cleanDigits,
        );

    if (!mounted) return;
    if (ok) {
      context.push('/otp-verification');
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(localeControllerProvider);
    final auth = ref.watch(authControllerProvider);
    final l10n = AppLocalizations.of(context);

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
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Vedic Brand Header
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.eco_rounded,
                          size: 38,
                          color: AppColors.secondaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      AppConstants.appName,
                      style: AppTypography.displayMedium.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      'B2B Wholesale Dairy Retailer Portal',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),

              // Welcome Heading & Subtitle
              Text(
                l10n.loginWelcomeHeading,
                style: AppTypography.headlineSmall.copyWith(
                  fontFamily: AppTypography.fontHeading,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                l10n.loginWelcomeSubtitle,
                style: AppTypography.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Country Code + Mobile Number Input
              YogTextField(
                label: l10n.mobileNumberLabel,
                hint: l10n.enterMobileHint,
                controller: _phoneController,
                errorText: _phoneError ?? auth.errorMessage,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                onChanged: (_) {
                  if (_phoneError != null) {
                    setState(() => _phoneError = null);
                  } else {
                    setState(() {});
                  }
                },
                prefixIcon: _buildCountrySelector(),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.smsOtpNotice,
                style: AppTypography.labelSmall.copyWith(
                  color: AppColors.textMuted,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Primary Continue Button (Disabled when invalid)
              YogButton(
                label: l10n.continueBtn,
                isLoading: auth.isLoading,
                onPressed:
                    (_isValidInput && !auth.isLoading) ? _handleContinue : null,
              ),
              const SizedBox(height: AppSpacing.xl),

              // Dev-Only Quick Scenario Helper (No Google Branding)
              Center(
                child: TextButton.icon(
                  onPressed: () {
                    MockPhoneScenariosSheet.show(
                      context,
                      onFillPhone: (digits) {
                        setState(() {
                          _phoneController.text = digits;
                          _phoneError = null;
                        });
                      },
                    );
                  },
                  icon: const Icon(
                    Icons.science_outlined,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  label: Text(
                    'Test Retailer Scenarios (Dev Mock)',
                    style: AppTypography.labelMedium.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Terms & Privacy Policy Notice
              Center(
                child: Text(
                  l10n.termsPrivacyNotice,
                  textAlign: TextAlign.center,
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCountrySelector() {
    return PopupMenuButton<String>(
      onSelected: (code) => setState(() => _countryCode = code),
      itemBuilder: (context) => const [
        PopupMenuItem(value: '+91', child: Text('🇮🇳 India (+91)')),
      ],
      child: Padding(
        padding: const EdgeInsets.only(left: AppSpacing.sm, right: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _countryCode,
              style: AppTypography.bodyLarge.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
            const Icon(
              Icons.arrow_drop_down_rounded,
              size: 18,
              color: AppColors.textSecondary,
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
