import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/design_system/tokens/app_colors.dart';
import '../../core/design_system/tokens/app_radius.dart';
import '../../core/design_system/tokens/app_spacing.dart';
import '../../core/design_system/tokens/app_typography.dart';
import '../../core/design_system/widgets/yog_button.dart';
import '../../core/design_system/widgets/yog_dropdown.dart';
import '../../core/design_system/widgets/yog_text_field.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/mock_engine/auth_controller.dart';

/// Screen 3: Multi-Step Retailer Business Registration (Phase 4 Mock Onboarding).
/// Steps: 1. Owner Info (Verified Phone Locked) -> 2. Business Info -> 3. Address Info -> 4. Review & Submit.
class RetailerRegistrationScreen extends ConsumerStatefulWidget {
  const RetailerRegistrationScreen({super.key});

  @override
  ConsumerState<RetailerRegistrationScreen> createState() =>
      _RetailerRegistrationScreenState();
}

class _RetailerRegistrationScreenState
    extends ConsumerState<RetailerRegistrationScreen> {
  int _currentStep = 0;

  // Step 1: Owner Info
  final _ownerNameController = TextEditingController();
  final _emailController = TextEditingController();

  // Step 2: Business Info
  final _shopNameController = TextEditingController();
  final _fssaiController = TextEditingController();
  String _businessType = 'Dairy Parlor';

  // Step 3: Address Info
  String _selectedArea = 'Kothrud / Paud Road';
  final _shopAddressController = TextEditingController();
  final _cityController = TextEditingController(text: 'Pune');
  final _districtController = TextEditingController(text: 'Pune');
  final _stateController = TextEditingController(text: 'Maharashtra');
  final _pincodeController = TextEditingController();
  bool _sameAsShopAddress = true;
  final _deliveryAddressController = TextEditingController();

  String? _stepError;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _ownerNameController.dispose();
    _emailController.dispose();
    _shopNameController.dispose();
    _fssaiController.dispose();
    _shopAddressController.dispose();
    _cityController.dispose();
    _districtController.dispose();
    _stateController.dispose();
    _pincodeController.dispose();
    _deliveryAddressController.dispose();
    super.dispose();
  }

  bool _validateCurrentStep() {
    setState(() => _stepError = null);

    if (_currentStep == 0) {
      if (_ownerNameController.text.trim().length < 2) {
        setState(() => _stepError = 'Please enter the owner full name.');
        return false;
      }
      final email = _emailController.text.trim();
      if (email.isNotEmpty && !email.contains('@')) {
        setState(() => _stepError = 'Please enter a valid email address.');
        return false;
      }
      return true;
    }

    if (_currentStep == 1) {
      if (_shopNameController.text.trim().length < 2) {
        setState(() => _stepError = 'Please enter your shop or dairy booth name.');
        return false;
      }
      final fssai = _fssaiController.text.trim();
      if (fssai.isNotEmpty && !RegExp(r'^\d{14}$').hasMatch(fssai)) {
        setState(() => _stepError = 'FSSAI number must be 14 digits if provided.');
        return false;
      }
      return true;
    }

    if (_currentStep == 2) {
      if (_shopAddressController.text.trim().length < 5) {
        setState(() => _stepError = 'Please enter your complete shop address.');
        return false;
      }
      if (_cityController.text.trim().isEmpty ||
          _districtController.text.trim().isEmpty ||
          _stateController.text.trim().isEmpty) {
        setState(() => _stepError = 'Please complete city, district, and state.');
        return false;
      }
      if (_pincodeController.text.trim().length != 6) {
        setState(() => _stepError = 'Please enter a valid 6-digit PIN code.');
        return false;
      }
      if (!_sameAsShopAddress &&
          _deliveryAddressController.text.trim().length < 5) {
        setState(() => _stepError = 'Please enter the separate delivery address.');
        return false;
      }
      return true;
    }

    return true;
  }

  void _nextStep() {
    if (!_validateCurrentStep()) return;
    if (_currentStep < 3) {
      setState(() => _currentStep += 1);
    }
  }

  void _previousStep() {
    if (_currentStep > 0) {
      setState(() {
        _stepError = null;
        _currentStep -= 1;
      });
    }
  }

  Future<void> _handleSubmit() async {
    setState(() => _isSubmitting = true);

    final authState = ref.read(authControllerProvider);
    final verifiedPhone =
        authState.verifiedPhoneE164 ?? authState.pendingPhoneE164 ?? '+919822077665';

    final fullShopAddress =
        '${_shopAddressController.text.trim()}, ${_cityController.text.trim()} ${_pincodeController.text.trim()}';
    final finalDeliveryAddress = _sameAsShopAddress
        ? fullShopAddress
        : '${_deliveryAddressController.text.trim()}, ${_cityController.text.trim()} ${_pincodeController.text.trim()}';

    final ok = await ref.read(authControllerProvider.notifier).registerRetailer(
          businessName: _shopNameController.text.trim(),
          ownerName: _ownerNameController.text.trim(),
          phone: verifiedPhone,
          email: _emailController.text.trim().isEmpty
              ? null
              : _emailController.text.trim(),
          businessType: _businessType,
          fssaiNumber: _fssaiController.text.trim().isEmpty
              ? null
              : _fssaiController.text.trim(),
          shopAddress: fullShopAddress,
          deliveryAddress: finalDeliveryAddress,
          city: _cityController.text.trim(),
          district: _districtController.text.trim(),
          stateName: _stateController.text.trim(),
          pincode: _pincodeController.text.trim(),
          area: _selectedArea,
        );

    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (!ok) {
      final l10n = AppLocalizations.of(context);
      final err = ref.read(authControllerProvider).errorMessage ??
          'Unable to submit registration. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.tr(err)),
          backgroundColor: AppColors.statusError,
        ),
      );
      return;
    }
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.tr('Registration complete! Welcome to YOG MILK.')),
        backgroundColor: AppColors.statusSuccess,
      ),
    );
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final authState = ref.watch(authControllerProvider);
    final verifiedPhone = authState.verifiedPhoneE164 ??
        authState.pendingPhoneE164 ??
        '+91 98220 77665';

    final stepTitles = [
      l10n.regStepOwner,
      l10n.regStepBusiness,
      l10n.regStepAddress,
      l10n.regStepReview,
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(l10n.tr('Complete Retailer Profile')),
        leading: _currentStep > 0
            ? IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: _previousStep,
              )
            : null,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Stepper Header
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.base,
                vertical: AppSpacing.md,
              ),
              child: Row(
                children: List.generate(stepTitles.length, (idx) {
                  final isActive = idx == _currentStep;
                  final isDone = idx < _currentStep;
                  return Expanded(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                height: 3,
                                color: idx == 0
                                    ? Colors.transparent
                                    : (isDone || isActive
                                        ? AppColors.primary
                                        : AppColors.borderSubtle),
                              ),
                            ),
                            Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: isDone
                                    ? AppColors.statusSuccess
                                    : (isActive
                                        ? AppColors.primary
                                        : AppColors.surfaceContainerLow),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isDone
                                      ? AppColors.statusSuccess
                                      : (isActive
                                          ? AppColors.primary
                                          : AppColors.borderSubtle),
                                ),
                              ),
                              child: Center(
                                child: isDone
                                    ? const Icon(
                                        Icons.check,
                                        size: 14,
                                        color: Colors.white,
                                      )
                                    : Text(
                                        '${idx + 1}',
                                        style: AppTypography.labelSmall.copyWith(
                                          color: isActive
                                              ? AppColors.onPrimary
                                              : AppColors.textMuted,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                              ),
                            ),
                            Expanded(
                              child: Container(
                                height: 3,
                                color: idx == stepTitles.length - 1
                                    ? Colors.transparent
                                    : (isDone
                                        ? AppColors.primary
                                        : AppColors.borderSubtle),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          stepTitles[idx],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelSmall.copyWith(
                            fontSize: 10,
                            fontWeight:
                                isActive ? FontWeight.w800 : FontWeight.w600,
                            color: isActive
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),

            // Form Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.base),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_stepError != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        margin: const EdgeInsets.only(bottom: AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.statusError.withValues(alpha: 0.08),
                          borderRadius: AppRadius.radiusMd,
                          border: Border.all(
                            color:
                                AppColors.statusError.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          l10n.tr(_stepError!),
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.statusError,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    if (_currentStep == 0) _buildStep1Owner(verifiedPhone, l10n),
                    if (_currentStep == 1) _buildStep2Business(l10n),
                    if (_currentStep == 2) _buildStep3Address(l10n),
                    if (_currentStep == 3)
                      _buildStep4Review(verifiedPhone, l10n),
                  ],
                ),
              ),
            ),

            // Bottom Navigation Controls
            Container(
              padding: const EdgeInsets.all(AppSpacing.base),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AppColors.borderSubtle)),
              ),
              child: Row(
                children: [
                  if (_currentStep > 0) ...[
                    Expanded(
                      flex: 2,
                      child: OutlinedButton(
                        onPressed: _isSubmitting ? null : _previousStep,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          shape: const RoundedRectangleBorder(
                            borderRadius: AppRadius.radiusMd,
                          ),
                        ),
                        child: Text(l10n.regBackBtn),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Expanded(
                    flex: 3,
                    child: YogButton(
                      label: _currentStep < 3
                          ? l10n.regNextBtn
                          : l10n.regSubmitBtn,
                      isLoading: _isSubmitting,
                      onPressed: _isSubmitting
                          ? null
                          : (_currentStep < 3 ? _nextStep : _handleSubmit),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep1Owner(String verifiedPhone, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.tr('1. Owner Information'),
          style: AppTypography.titleMedium.copyWith(
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          l10n.tr(
            'Your mobile number has been verified via OTP and is locked to your account.',
          ),
          style: AppTypography.bodySmall.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),

        // Read-only Verified Phone Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.statusSuccess.withValues(alpha: 0.08),
            borderRadius: AppRadius.radiusMd,
            border: Border.all(
              color: AppColors.statusSuccess.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.verified_rounded,
                color: AppColors.statusSuccess,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.tr('VERIFIED MOBILE NUMBER'),
                      style: AppTypography.labelSmall.copyWith(
                        fontSize: 10,
                        color: AppColors.statusSuccess,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      verifiedPhone,
                      style: AppTypography.titleSmall.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.lock_outline_rounded, size: 16, color: AppColors.textMuted),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        YogTextField(
          label: l10n.tr('Proprietor / Owner Full Name *'),
          hint: l10n.tr('e.g. Suresh Shinde'),
          controller: _ownerNameController,
          prefixIcon: const Icon(Icons.person_outline, color: AppColors.secondary, size: 20),
        ),
        const SizedBox(height: AppSpacing.md),
        YogTextField(
          label: l10n.tr('Email Address (Optional)'),
          hint: 'e.g. krishna.dairy@example.com',
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          prefixIcon: const Icon(Icons.email_outlined, color: AppColors.secondary, size: 20),
        ),
      ],
    );
  }

  Widget _buildStep2Business(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.tr('2. Dairy Booth / Business Identity'),
          style: AppTypography.titleMedium.copyWith(
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          l10n.tr(
            'YOG MILK supplies pure non-GST agricultural dairy produce exclusively to verified businesses.',
          ),
          style: AppTypography.bodySmall.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),
        YogTextField(
          label: l10n.tr('Shop / Dairy Booth Name *'),
          hint: l10n.tr('e.g. Shree Krishna Daily Dairy'),
          controller: _shopNameController,
          prefixIcon: const Icon(Icons.storefront_outlined, color: AppColors.secondary, size: 20),
        ),
        const SizedBox(height: AppSpacing.md),
        YogDropdown<String>(
          label: l10n.tr('Business Type'),
          value: _businessType,
          items: [
            DropdownMenuItem(
              value: 'Dairy Parlor',
              child: Text(l10n.tr('Dairy Parlor / Milk Booth')),
            ),
            DropdownMenuItem(
              value: 'Kirana & Daily Needs',
              child: Text(l10n.tr('Kirana & Daily Needs Store')),
            ),
            DropdownMenuItem(
              value: 'Sweet Mart',
              child: Text(l10n.tr('Sweet Mart & Mithai')),
            ),
            DropdownMenuItem(
              value: 'Institutional / Caterer',
              child: Text(l10n.tr('Institutional / Hotel / Caterer')),
            ),
          ],
          onChanged: (val) {
            if (val != null) setState(() => _businessType = val);
          },
        ),
        const SizedBox(height: AppSpacing.md),
        YogTextField(
          label: l10n.tr('FSSAI License Number (Optional)'),
          hint: l10n.tr('14-digit FSSAI number (e.g. 11522036000192)'),
          controller: _fssaiController,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(14),
          ],
          prefixIcon: const Icon(Icons.verified_outlined, color: AppColors.secondary, size: 20),
        ),
      ],
    );
  }

  Widget _buildStep3Address(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.tr('3. Shop & Dawn Delivery Address'),
          style: AppTypography.titleMedium.copyWith(
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        YogDropdown<String>(
          label: l10n.tr('Delivery Area / Locality'),
          value: _selectedArea,
          items: [
            DropdownMenuItem(
              value: 'Kothrud / Paud Road',
              child: Text(l10n.tr('Kothrud & Paud Road')),
            ),
            DropdownMenuItem(
              value: 'Deccan / Karve Road',
              child: Text(l10n.tr('Deccan & Karve Road')),
            ),
            DropdownMenuItem(
              value: 'Hadapsar / Gadital',
              child: Text(l10n.tr('Hadapsar & Magarpatta')),
            ),
            DropdownMenuItem(
              value: 'Wakad / Hinjewadi',
              child: Text(l10n.tr('Wakad & Hinjewadi')),
            ),
          ],
          onChanged: (val) {
            if (val != null) setState(() => _selectedArea = val);
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        YogTextField(
          label: l10n.tr('Shop Address & Street / Locality *'),
          hint: l10n.tr('Shop no., building, street, landmark'),
          controller: _shopAddressController,
          maxLines: 2,
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: YogTextField(
                label: l10n.tr('City *'),
                hint: 'Pune',
                controller: _cityController,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: YogTextField(
                label: l10n.tr('District *'),
                hint: 'Pune',
                controller: _districtController,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: YogTextField(
                label: l10n.tr('State *'),
                hint: 'Maharashtra',
                controller: _stateController,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: YogTextField(
                label: l10n.tr('PIN Code *'),
                hint: '411038',
                controller: _pincodeController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _sameAsShopAddress,
          activeColor: AppColors.primary,
          checkColor: AppColors.onPrimary,
          title: Text(
            l10n.regSameAsShop,
            style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w600),
          ),
          onChanged: (val) => setState(() => _sameAsShopAddress = val ?? true),
        ),
        if (!_sameAsShopAddress) ...[
          const SizedBox(height: AppSpacing.xs),
          YogTextField(
            label: l10n.tr('Separate Delivery Drop Address *'),
            hint: l10n.tr('Cold-room / godown address for 5:30 AM drop'),
            controller: _deliveryAddressController,
            maxLines: 2,
          ),
        ],
      ],
    );
  }

  Widget _buildStep4Review(String verifiedPhone, AppLocalizations l10n) {
    final fullShop =
        '${_shopAddressController.text.trim()}, ${_cityController.text.trim()}, ${_districtController.text.trim()}, ${_stateController.text.trim()} - ${_pincodeController.text.trim()}';
    final deliveryAddr = _sameAsShopAddress
        ? fullShop
        : '${_deliveryAddressController.text.trim()}, ${_cityController.text.trim()} - ${_pincodeController.text.trim()}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.tr('4. Review & Submit Application'),
          style: AppTypography.titleMedium.copyWith(
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          l10n.tr(
            'Upon submission, your YOG MILK retailer account becomes active immediately.',
          ),
          style: AppTypography.bodySmall.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),
        _reviewCard(
          l10n: l10n,
          title: l10n.regStepOwner,
          onEdit: () => setState(() => _currentStep = 0),
          rows: [
            (l10n.tr('Owner Name'), _ownerNameController.text.trim()),
            (l10n.tr('Verified Mobile'), verifiedPhone),
            if (_emailController.text.trim().isNotEmpty)
              (l10n.tr('Email'), _emailController.text.trim()),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        _reviewCard(
          l10n: l10n,
          title: l10n.regStepBusiness,
          onEdit: () => setState(() => _currentStep = 1),
          rows: [
            (l10n.tr('Business Name'), _shopNameController.text.trim()),
            (l10n.tr('Business Type'), l10n.tr(_businessType)),
            if (_fssaiController.text.trim().isNotEmpty)
              (l10n.tr('FSSAI No.'), _fssaiController.text.trim()),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        _reviewCard(
          l10n: l10n,
          title: l10n.regStepAddress,
          onEdit: () => setState(() => _currentStep = 2),
          rows: [
            (l10n.tr('Route Zone'), l10n.tr(_selectedArea)),
            (l10n.tr('Shop Address'), fullShop),
            (l10n.tr('Delivery Drop'), deliveryAddr),
          ],
        ),
      ],
    );
  }

  Widget _reviewCard({
    required AppLocalizations l10n,
    required String title,
    required VoidCallback onEdit,
    required List<(String, String)> rows,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusMd,
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title.toUpperCase(),
                style: AppTypography.labelSmall.copyWith(
                  color: AppColors.secondary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              TextButton(
                onPressed: onEdit,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(40, 24),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(l10n.tr('Edit')),
              ),
            ],
          ),
          const Divider(height: AppSpacing.sm),
          ...rows.map(
            (r) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(
                      r.$1,
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      r.$2,
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
