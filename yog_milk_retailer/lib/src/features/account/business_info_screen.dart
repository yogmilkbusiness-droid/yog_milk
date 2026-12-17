import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/design_system/tokens/app_colors.dart';
import '../../core/design_system/tokens/app_radius.dart';
import '../../core/design_system/tokens/app_spacing.dart';
import '../../core/design_system/tokens/app_typography.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/mock_engine/auth_controller.dart';

/// Retailer Business Profile & FSSAI Verification Screen
class BusinessInfoScreen extends ConsumerWidget {
  const BusinessInfoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final authState = ref.watch(authControllerProvider);
    final profile = authState.profile;

    final businessName = profile?.businessName ?? 'Om Sai Dairy & Sweets';
    final ownerName = profile?.ownerName ?? 'Ramesh Patil';
    final phone = profile?.phone ?? '+91 98220 12345';
    final email = profile?.email ?? 'ramesh.patil.dairy@gmail.com';
    final hasFssai = (profile?.fssaiNumber?.trim().isNotEmpty ?? false);
    final fssaiLicense = hasFssai
        ? profile!.fssaiNumber!.trim()
        : l10n.tr('Not Provided');
    final accountCode = profile?.accountCode ?? l10n.tr('Active Account');
    final registeredAddress = profile?.deliveryAddress ??
        'Shop No. 4, Anand Nagar, Paud Road, Kothrud, Pune 411038';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: Text(
          l10n.businessInfo,
          style: AppTypography.titleLarge.copyWith(
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          // 1. Business Header Card
          Container(
            padding: const EdgeInsets.all(AppSpacing.base),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: AppRadius.radiusXl,
              border: Border.all(color: AppColors.borderSubtle),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x062B2118),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: AppRadius.radiusLg,
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.storefront_rounded,
                      color: AppColors.onPrimary,
                      size: 30,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        businessName,
                        style: AppTypography.titleLarge.copyWith(
                          fontWeight: FontWeight.w900,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.statusSuccessContainer,
                              borderRadius: AppRadius.radiusPill,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.verified_rounded,
                                  size: 11,
                                  color: AppColors.statusSuccess,
                                ),
                                const SizedBox(width: 3),
                                Flexible(
                                  child: Text(
                                    hasFssai
                                        ? l10n.tr('Active Retailer · FSSAI Provided')
                                        : l10n.tr('Active Retailer'),
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.labelSmall.copyWith(
                                      color: AppColors.onStatusSuccess,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 9.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // 2. Regulatory & FSSAI Information
          Container(
            padding: const EdgeInsets.all(AppSpacing.base),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: AppRadius.radiusXl,
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.badge_outlined,
                        color: AppColors.secondary, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.tr('Regulatory Credentials'),
                        style: AppTypography.titleMedium.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildInfoRow(
                        context,
                        label: l10n.fssaiLicNumber,
                        value: fssaiLicense,
                        isCopyable: hasFssai,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _showEditFssaiDialog(
                        context,
                        ref,
                        profile?.fssaiNumber,
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: Text(hasFssai ? l10n.tr('Edit') : l10n.tr('Add')),
                    ),
                  ],
                ),
                const Divider(height: 16, color: AppColors.borderSubtle),
                _buildInfoRow(
                  context,
                  label: l10n.tr('Retailer Account Code'),
                  value: accountCode,
                  isCopyable: profile?.accountCode != null,
                ),
                const Divider(height: 16, color: AppColors.borderSubtle),
                _buildInfoRow(
                  context,
                  label: l10n.tr('Proprietor / Owner'),
                  value: ownerName,
                ),
                const Divider(height: 16, color: AppColors.borderSubtle),
                _buildInfoRow(
                  context,
                  label: l10n.tr('Registered Phone'),
                  value: phone,
                ),
                const Divider(height: 16, color: AppColors.borderSubtle),
                _buildInfoRow(
                  context,
                  label: l10n.tr('Email'),
                  value: email,
                ),
                const Divider(height: 16, color: AppColors.borderSubtle),
                _buildInfoRow(
                  context,
                  label: l10n.tr('Registered Shop Address'),
                  value: registeredAddress,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // 3. Legal Non-GST Agricultural Supply Notice Card (Rule 4.5 Compliance)
          Container(
            padding: const EdgeInsets.all(AppSpacing.base),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerHigh,
              borderRadius: AppRadius.radiusXl,
              border: Border.all(color: AppColors.borderOutline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.shield_outlined,
                      color: AppColors.secondary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.taxExemptionTitle,
                        style: AppTypography.titleSmall.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.taxExemptionDesc,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textPrimary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.8),
                    borderRadius: AppRadius.radiusMd,
                  ),
                  child: Text(
                    l10n.tr('Commercial non-GST delivery memos / farm bills are issued sequentially with FSSAI Reg. No. 11519036000281. No GSTIN, SAC/HSN codes, or tax liabilities are charged or collected.'),
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    BuildContext context, {
    required String label,
    required String value,
    bool isCopyable = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: AppTypography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (isCopyable) ...[
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: value));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          AppLocalizations.of(context).trParams(
                            '{label} copied to clipboard!',
                            {'label': label},
                          ),
                        ),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  child: const Icon(
                    Icons.content_copy_rounded,
                    size: 14,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _showEditFssaiDialog(
    BuildContext context,
    WidgetRef ref,
    String? currentFssai,
  ) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(text: currentFssai ?? '');
    String? errorText;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(l10n.tr('FSSAI Number (Optional)')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.tr('Enter your 14-digit FSSAI license number, or leave blank to remove it.'),
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                maxLength: 14,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(14),
                ],
                decoration: InputDecoration(
                  labelText: l10n.tr('FSSAI Number (Optional)'),
                  hintText: l10n.tr('14-digit FSSAI number'),
                  errorText: errorText,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(dialogCtx).pop(),
              child: Text(l10n.tr('Cancel')),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final trimmed = controller.text.trim();
                      if (trimmed.isNotEmpty &&
                          !RegExp(r'^\d{14}$').hasMatch(trimmed)) {
                        setDialogState(
                          () => errorText = l10n.tr(
                            'FSSAI number must be 14 digits if provided.',
                          ),
                        );
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        errorText = null;
                      });
                      final ok = await ref
                          .read(authControllerProvider.notifier)
                          .updateFssaiNumber(trimmed.isEmpty ? null : trimmed);
                      if (!dialogCtx.mounted) return;
                      Navigator.of(dialogCtx).pop();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? (trimmed.isEmpty
                                      ? l10n.tr('FSSAI number cleared.')
                                      : l10n.tr('FSSAI number updated.'))
                                  : l10n.tr('Unable to update FSSAI number.'),
                            ),
                          ),
                        );
                      }
                    },
              child: Text(saving ? l10n.tr('Saving...') : l10n.tr('Save')),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
  }
}
