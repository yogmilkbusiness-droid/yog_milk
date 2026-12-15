import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/design_system/tokens/app_colors.dart';
import '../../core/design_system/tokens/app_radius.dart';
import '../../core/design_system/tokens/app_spacing.dart';
import '../../core/design_system/tokens/app_typography.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/mock_engine/auth_controller.dart';
import '../../core/mock_engine/contracts/retailer_repository.dart';
import '../../core/mock_engine/seed/mock_retailers.dart';

/// Development-only Phone Auth Scenario Picker.
/// Replaces legacy MockGoogleSignInSheet for testing phone OTP & approval states.
class MockPhoneScenariosSheet extends ConsumerWidget {
  final ValueChanged<String>? onFillPhone;

  const MockPhoneScenariosSheet({super.key, this.onFillPhone});

  static Future<void> show(
    BuildContext context, {
    ValueChanged<String>? onFillPhone,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => MockPhoneScenariosSheet(onFillPhone: onFillPhone),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(AppRadius.xxl),
          topRight: Radius.circular(AppRadius.xxl),
        ),
      ),
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.borderOutline.withValues(alpha: 0.5),
                    borderRadius: AppRadius.radiusPill,
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: AppColors.surfaceContainerHigh,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.phonelink_setup_rounded,
                      color: AppColors.secondary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.tr('Mock Phone Auth Scenarios (Dev)'),
                          style: AppTypography.titleMedium.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          l10n.tr('Mock OTP for all numbers: 123456 · Expired test: 000000'),
                          style: AppTypography.labelSmall.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: AppSpacing.lg),
              if (onFillPhone != null) ...[
                _buildPhoneFillTile(
                  context,
                  name: l10n.tr('New Unregistered Retailer'),
                  phoneDigits: '9822077665',
                  subtitle: l10n.tr('+91 98220 77665 · Opens Registration Flow'),
                  badgeText: l10n.tr('NEW'),
                  badgeColor: AppColors.secondary,
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              _buildAccountTile(
                context,
                profile: mockRetailerApproved,
                badgeText: l10n.tr('ACTIVE (COD BLOCK)'),
                badgeColor: AppColors.statusWarning,
                onTap: () => _applyScenario(context, ref, mockRetailerApproved),
              ),
              const SizedBox(height: AppSpacing.xs),
              _buildAccountTile(
                context,
                profile: mockRetailerClean,
                badgeText: l10n.tr('ACTIVE'),
                badgeColor: AppColors.statusSuccess,
                onTap: () => _applyScenario(context, ref, mockRetailerClean),
              ),
              const SizedBox(height: AppSpacing.xs),
              _buildAccountTile(
                context,
                profile: mockRetailerPendingApproval,
                badgeText: l10n.tr('PENDING_APPROVAL'),
                badgeColor: AppColors.secondary,
                onTap: () =>
                    _applyScenario(context, ref, mockRetailerPendingApproval),
              ),
              const SizedBox(height: AppSpacing.xs),
              _buildAccountTile(
                context,
                profile: mockRetailerOnHold,
                badgeText: l10n.tr('SUSPENDED'),
                badgeColor: AppColors.statusWarning,
                onTap: () => _applyScenario(context, ref, mockRetailerOnHold),
              ),
              const SizedBox(height: AppSpacing.xs),
              _buildAccountTile(
                context,
                profile: mockRetailerRejected,
                badgeText: l10n.tr('REJECTED'),
                badgeColor: AppColors.statusError,
                onTap: () => _applyScenario(context, ref, mockRetailerRejected),
              ),
              const SizedBox(height: AppSpacing.xs),
              _buildAccountTile(
                context,
                profile: mockRetailerDeactivated,
                badgeText: l10n.tr('DEACTIVATED'),
                badgeColor: AppColors.textMuted,
                onTap: () =>
                    _applyScenario(context, ref, mockRetailerDeactivated),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _applyScenario(
    BuildContext context,
    WidgetRef ref,
    RetailerProfileEntity profile,
  ) {
    if (onFillPhone != null) {
      final digits = profile.phone.replaceAll(RegExp(r'\D'), '');
      final tenDigits =
          digits.length >= 10 ? digits.substring(digits.length - 10) : digits;
      Navigator.pop(context);
      onFillPhone!(tenDigits);
      return;
    }

    Navigator.pop(context);
    ref.read(authControllerProvider.notifier).selectMockScenario(profile);
    if (profile.isActive) {
      context.go('/home');
    } else if (profile.isPendingApproval) {
      context.go('/approval-pending');
    } else {
      context.go('/account-status');
    }
  }

  Widget _buildPhoneFillTile(
    BuildContext context, {
    required String name,
    required String phoneDigits,
    required String subtitle,
    required String badgeText,
    required Color badgeColor,
  }) {
    return InkWell(
      onTap: () {
        Navigator.pop(context);
        onFillPhone?.call(phoneDigits);
      },
      borderRadius: AppRadius.radiusMd,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.borderSubtle),
          borderRadius: AppRadius.radiusMd,
        ),
        child: Row(
          children: [
            const CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.surfaceContainerHigh,
              child: Icon(
                Icons.person_add_alt_1_rounded,
                size: 18,
                color: AppColors.secondary,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: AppTypography.titleSmall.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.12),
                borderRadius: AppRadius.radiusPill,
              ),
              child: Text(
                badgeText,
                style: AppTypography.labelSmall.copyWith(
                  color: badgeColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 9,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountTile(
    BuildContext context, {
    required RetailerProfileEntity profile,
    required String badgeText,
    required Color badgeColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.radiusMd,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.borderSubtle),
          borderRadius: AppRadius.radiusMd,
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.primary,
              child: Text(
                profile.ownerName[0],
                style: const TextStyle(
                  color: AppColors.onPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.businessName,
                    style: AppTypography.titleSmall.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${profile.ownerName} • ${profile.phone}',
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.12),
                borderRadius: AppRadius.radiusPill,
              ),
              child: Text(
                badgeText,
                style: AppTypography.labelSmall.copyWith(
                  color: badgeColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 9,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

