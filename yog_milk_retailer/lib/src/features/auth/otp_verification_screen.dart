import 'dart:async';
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
import '../../core/localization/app_localizations.dart';
import '../../core/mock_engine/auth_controller.dart';
import '../../core/mock_engine/mock_auth_repository.dart';

/// Screen 2: 6-Digit OTP Verification (Phase 4 Mock Phone Auth).
/// Features auto-focus, backspace navigation, paste support, resend countdown,
/// and transitions through profile verification before routing by account status.
class OtpVerificationScreen extends ConsumerStatefulWidget {
  const OtpVerificationScreen({super.key});

  @override
  ConsumerState<OtpVerificationScreen> createState() =>
      _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends ConsumerState<OtpVerificationScreen> {
  static const int _otpLength = 6;

  late final List<TextEditingController> _controllers;
  late final List<FocusNode> _focusNodes;

  Timer? _resendTimer;
  int _secondsRemaining = MockAuthRepository.defaultResendCooldownSeconds;
  bool _isCheckingProfile = false;
  bool _isVerifiedSuccess = false;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(_otpLength, (_) => TextEditingController());
    _focusNodes = List.generate(_otpLength, (_) => FocusNode());

    final authState = ref.read(authControllerProvider);
    _secondsRemaining = authState.resendCooldownSeconds;
    _startResendTimer();
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        timer.cancel();
        setState(() => _secondsRemaining = 0);
      } else {
        setState(() => _secondsRemaining -= 1);
      }
    });
  }

  String get _currentOtp => _controllers.map((c) => c.text).join();
  bool get _isOtpComplete => _currentOtp.length == _otpLength;

  void _handleDigitChange(int index, String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');

    // Handle paste of full/partial OTP string
    if (digits.length > 1) {
      for (int i = 0; i < _otpLength; i++) {
        _controllers[i].text = i < digits.length ? digits[i] : '';
      }
      if (digits.length >= _otpLength) {
        _focusNodes.last.unfocus();
      } else {
        _focusNodes[digits.length].requestFocus();
      }
      setState(() {});
      return;
    }

    if (digits.isNotEmpty) {
      _controllers[index].text = digits[0];
      _controllers[index].selection = const TextSelection.collapsed(offset: 1);
      if (index < _otpLength - 1) {
        _focusNodes[index + 1].requestFocus();
      } else {
        _focusNodes[index].unfocus();
      }
    } else if (index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
    setState(() {});
  }

  Future<void> _handleVerify() async {
    if (!_isOtpComplete) return;

    final resolvedStatus = await ref
        .read(authControllerProvider.notifier)
        .verifyOtp(_currentOtp);

    if (!mounted || resolvedStatus == null) return;

    setState(() {
      _isVerifiedSuccess = true;
      _isCheckingProfile = true;
    });

    await Future.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;

    switch (resolvedStatus) {
      case AuthStatus.approved:
        context.go('/home');
      case AuthStatus.profileIncomplete:
        context.go('/complete-profile');
      case AuthStatus.pendingApproval:
        context.go('/approval-pending');
      case AuthStatus.suspended:
      case AuthStatus.rejected:
      case AuthStatus.deactivated:
        context.go('/account-status');
      case AuthStatus.unauthenticated:
      case AuthStatus.otpPending:
        break;
    }
  }

  Future<void> _handleResend() async {
    if (_secondsRemaining > 0) return;
    final ok = await ref.read(authControllerProvider.notifier).resendOtp();
    if (!mounted || !ok) return;

    for (final c in _controllers) {
      c.clear();
    }
    _focusNodes.first.requestFocus();
    setState(() {
      _secondsRemaining = ref.read(authControllerProvider).resendCooldownSeconds;
    });
    _startResendTimer();
  }

  void _handleChangeNumber() {
    ref.read(authControllerProvider.notifier).changePhoneNumber();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/welcome');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = ref.watch(authControllerProvider);
    final maskedPhone = auth.maskedPhone ?? '+91 XXXXXXX000';

    if (_isCheckingProfile) {
      return _buildProfileCheckTransition(l10n);
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.primary),
          onPressed: _handleChangeNumber,
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Brand Pill
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: AppRadius.radiusPill,
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.spa_rounded,
                      size: 16,
                      color: AppColors.secondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      AppConstants.appName,
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              Text(
                l10n.verifyNumberHeading,
                style: AppTypography.headlineMedium.copyWith(
                  fontFamily: AppTypography.fontHeading,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${l10n.otpSentPrefix} $maskedPhone.',
                style: AppTypography.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextButton.icon(
                onPressed: auth.isLoading ? null : _handleChangeNumber,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 16,
                  color: AppColors.secondary,
                ),
                label: Text(
                  l10n.changeMobileNumber,
                  style: AppTypography.labelMedium.copyWith(
                    color: AppColors.secondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // 6-Digit OTP Boxes
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(_otpLength, (index) {
                  final hasError = auth.errorMessage != null;
                  return SizedBox(
                    width: 46,
                    height: 56,
                    child: KeyboardListener(
                      focusNode: FocusNode(skipTraversal: true),
                      onKeyEvent: (event) {
                        if (event is KeyDownEvent &&
                            event.logicalKey == LogicalKeyboardKey.backspace &&
                            _controllers[index].text.isEmpty &&
                            index > 0) {
                          _controllers[index - 1].clear();
                          _focusNodes[index - 1].requestFocus();
                          setState(() {});
                        }
                      },
                      child: TextField(
                        key: ValueKey('otp_box_$index'),
                        controller: _controllers[index],
                        focusNode: _focusNodes[index],
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        textInputAction: index == _otpLength - 1
                            ? TextInputAction.done
                            : TextInputAction.next,
                        maxLength: _otpLength, // Allows pasting 6 digits
                        style: AppTypography.titleLarge.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: InputDecoration(
                          counterText: '',
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: EdgeInsets.zero,
                          enabledBorder: OutlineInputBorder(
                            borderRadius: AppRadius.radiusMd,
                            borderSide: BorderSide(
                              color: hasError
                                  ? AppColors.statusError
                                  : AppColors.borderSubtle,
                              width: 1.5,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: AppRadius.radiusMd,
                            borderSide: BorderSide(
                              color: hasError
                                  ? AppColors.statusError
                                  : AppColors.primary,
                              width: 2,
                            ),
                          ),
                        ),
                        onChanged: (val) => _handleDigitChange(index, val),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: AppSpacing.md),

              // Error Banner
              if (auth.errorMessage != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.statusError.withValues(alpha: 0.08),
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(
                      color: AppColors.statusError.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: AppColors.statusError,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          auth.errorMessage!,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.statusError,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              // Development-only Mock OTP Notice
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: AppRadius.radiusMd,
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.developer_mode_rounded,
                      color: AppColors.primary,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Dev Mock Mode: Use OTP 123456 to verify (or 000000 for expired state). No live SMS sent.',
                        style: AppTypography.labelSmall.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              // Verify CTA
              YogButton(
                label: l10n.verifyOtpBtn,
                isLoading: auth.isLoading,
                onPressed:
                    (_isOtpComplete && !auth.isLoading) ? _handleVerify : null,
              ),
              const SizedBox(height: AppSpacing.lg),

              // Resend Timer / Button
              Center(
                child: _secondsRemaining > 0
                    ? Text(
                        '${l10n.resendInPrefix} ${_secondsRemaining}s',
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : TextButton(
                        onPressed: auth.isLoading ? null : _handleResend,
                        child: Text(
                          l10n.resendOtpBtn,
                          style: AppTypography.labelLarge.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileCheckTransition(AppLocalizations l10n) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: _isVerifiedSuccess
                        ? AppColors.statusSuccess.withValues(alpha: 0.12)
                        : AppColors.surfaceContainerLow,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.verified_rounded,
                    color: AppColors.statusSuccess,
                    size: 44,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  l10n.checkingRetailerProfile,
                  textAlign: TextAlign.center,
                  style: AppTypography.titleLarge.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                const SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: AppColors.secondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

