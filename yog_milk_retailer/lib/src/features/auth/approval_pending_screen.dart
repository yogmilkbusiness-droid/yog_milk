import 'package:flutter/material.dart';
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

/// Approval Pending Screen matching Stitch: yog_milk_approval_pending.
class ApprovalPendingScreen extends ConsumerWidget {
  const ApprovalPendingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final auth = ref.watch(authControllerProvider);
    final shopName =
        auth.profile?.businessName ?? l10n.tr('Your Dairy Booth');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(l10n.tr('Application Status')),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: l10n.tr('Refresh Approval Status'),
            onPressed: auth.isLoading
                ? null
                : () => ref
                    .read(authControllerProvider.notifier)
                    .refreshProfileStatus(),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: AppSpacing.lg),
                      // Hourglass Container
                      Container(
                        width: 90,
                        height: 90,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.primary,
                            width: 2,
                          ),
                        ),
                        child: const Icon(
                          Icons.hourglass_top_rounded,
                          size: 44,
                          color: AppColors.secondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Verification Badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.xxs,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.statusWarningContainer,
                          borderRadius: AppRadius.radiusPill,
                        ),
                        child: Text(
                          l10n.tr('UNDER VERIFICATION'),
                          style: AppTypography.labelSmall.copyWith(
                            color: AppColors.onStatusWarning,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Headline
                      Text(
                        l10n.tr('Application Submitted'),
                        style: AppTypography.headlineMedium.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        l10n.trParams(
                          'Registration details for {shopName} have been received by YOG MILK Central Operations.',
                          {'shopName': shopName},
                        ),
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // Reference Card
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.base),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: AppRadius.radiusLg,
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    l10n.tr('Application Reference'),
                                    style: AppTypography.bodySmall,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '#APP-2026-7719',
                                  style: AppTypography.titleSmall.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: AppSpacing.lg),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    l10n.tr('Expected Turnaround'),
                                    style: AppTypography.bodySmall,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  l10n.tr('Within 24 Hours'),
                                  style: AppTypography.titleSmall.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.secondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // 3-Stage Timeline
                      _buildTimeline(l10n),
                      const SizedBox(height: AppSpacing.xl),

                      // Phone Support
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.phone_in_talk_outlined,
                            size: 16,
                            color: AppColors.secondary,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Flexible(
                            child: Text(
                              '${l10n.tr('Support')}: ${AppConstants.supportPhone}',
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelMedium.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // Bottom Actions
              Column(
                children: [
                  YogButton(
                    label: l10n.signOutUseAnother,
                    icon: const Icon(Icons.logout_rounded, size: 20),
                    onPressed: () async {
                      await ref.read(authControllerProvider.notifier).signOut();
                      if (context.mounted) {
                        context.go('/welcome');
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  YogButton.text(
                    label: auth.isLoading
                        ? l10n.tr('Checking Status...')
                        : l10n.tr('Refresh Approval Status'),
                    onPressed: auth.isLoading
                        ? null
                        : () => ref
                            .read(authControllerProvider.notifier)
                            .refreshProfileStatus(),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimeline(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        children: [
          _buildTimelineItem(
            step: 1,
            title: l10n.tr('Shop & FSSAI Details Sent'),
            subtitle: l10n.tr('Details received by our team'),
            isCompleted: true,
          ),
          const SizedBox(height: AppSpacing.md),
          _buildTimelineItem(
            step: 2,
            title: l10n.tr('Account Review & Approval'),
            subtitle: l10n.tr('Our team is checking your shop details'),
            isCurrent: true,
          ),
          const SizedBox(height: AppSpacing.md),
          _buildTimelineItem(
            step: 3,
            title: l10n.tr('Start Ordering'),
            subtitle:
                l10n.tr('You will get an SMS when your account is approved'),
            isUpcoming: true,
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineItem({
    required int step,
    required String title,
    required String subtitle,
    bool isCompleted = false,
    bool isCurrent = false,
    bool isUpcoming = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: isCompleted
              ? AppColors.statusSuccess
              : isCurrent
              ? AppColors.primary
              : AppColors.surfaceContainerHigh,
          child: isCompleted
              ? const Icon(Icons.check, size: 14, color: Colors.white)
              : Text(
                  '$step',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isCurrent
                        ? AppColors.onPrimary
                        : AppColors.textMuted,
                  ),
                ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTypography.titleSmall.copyWith(
                  fontWeight: FontWeight.w700,
                  color: isCurrent
                      ? AppColors.secondary
                      : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
