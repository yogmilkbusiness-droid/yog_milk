import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/design_system/tokens/app_colors.dart';
import '../../core/design_system/tokens/app_radius.dart';
import '../../core/design_system/tokens/app_spacing.dart';
import '../../core/design_system/tokens/app_typography.dart';
import '../../core/design_system/widgets/yog_button.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/mock_engine/auth_controller.dart';

/// Unified Account Restriction & Status Screen for SUSPENDED, REJECTED, and DEACTIVATED retailers.
class AccountStatusScreen extends ConsumerWidget {
  const AccountStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final authState = ref.watch(authControllerProvider);
    final profile = authState.profile;

    final isRejected = authState.status == AuthStatus.rejected;
    final isDeactivated = authState.status == AuthStatus.deactivated;

    final badgeText = isRejected
        ? l10n.statusRejectedBadge
        : isDeactivated
            ? l10n.statusDeactivatedBadge
            : l10n.statusSuspendedBadge;

    final headline = isRejected
        ? l10n.statusRejectedTitle
        : isDeactivated
            ? l10n.statusDeactivatedTitle
            : l10n.statusSuspendedTitle;

    final description = isRejected
        ? l10n.statusRejectedDesc
        : isDeactivated
            ? l10n.statusDeactivatedDesc
            : l10n.statusSuspendedDesc;

    final statusColor = isRejected
        ? AppColors.statusError
        : isDeactivated
            ? AppColors.textMuted
            : AppColors.secondary;

    final iconData = isRejected
        ? Icons.cancel_outlined
        : isDeactivated
            ? Icons.person_off_outlined
            : Icons.pause_circle_outline_rounded;

    final customerId = profile?.accountCode ?? 'YM-ACC-0942';
    final reason = profile?.holdReason ??
        l10n.tr('Please contact YOG MILK Central Operations for account verification and assistance.');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppColors.textPrimary),
            tooltip: l10n.tr('Refresh Account Status'),
            onPressed: authState.isLoading
                ? null
                : () => ref
                    .read(authControllerProvider.notifier)
                    .refreshProfileStatus(),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            children: [
              const SizedBox(height: AppSpacing.md),
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(iconData, size: 48, color: statusColor),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Status Pill
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: AppRadius.radiusPill,
                ),
                child: Text(
                  badgeText.toUpperCase(),
                  style: AppTypography.labelSmall.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              Text(
                headline,
                textAlign: TextAlign.center,
                style: AppTypography.headlineSmall.copyWith(
                  fontFamily: AppTypography.fontHeading,
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                description,
                textAlign: TextAlign.center,
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Account ID Chip
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: AppRadius.radiusLg,
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          const Icon(
                            Icons.badge_outlined,
                            size: 18,
                            color: AppColors.secondary,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              '${profile?.businessName ?? 'Retailer'} • $customerId',
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelMedium.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: customerId));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              l10n.trParams('Copied ID: {id}', {
                                'id': customerId,
                              }),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Reason Card
              Container(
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
                    Text(
                      l10n.statusDetails,
                      style: AppTypography.titleSmall.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      reason,
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              // Support CTA
              YogButton(
                label: l10n.contactWhatsapp,
                icon: const Icon(Icons.support_agent_rounded, size: 18),
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        l10n.tr('Opening YOG MILK Support Desk (+91 20 2560 9900)...'),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.sm),

              // Sign Out & Switch Number
              OutlinedButton.icon(
                onPressed: () async {
                  await ref.read(authControllerProvider.notifier).signOut();
                  if (context.mounted) {
                    context.go('/welcome');
                  }
                },
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadius.radiusMd,
                  ),
                ),
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: Text(l10n.signOutUseAnother),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
