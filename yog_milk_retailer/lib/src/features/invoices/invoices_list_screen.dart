library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/design_system/tokens/app_colors.dart';
import '../../core/design_system/tokens/app_radius.dart';
import '../../core/design_system/tokens/app_spacing.dart';
import '../../core/design_system/tokens/app_typography.dart';
import '../../core/design_system/widgets/yog_ambient_background.dart';
import '../../core/design_system/widgets/yog_bottom_navigation_bar.dart';
import '../../core/design_system/widgets/yog_button.dart';
import '../../core/design_system/widgets/yog_empty_state.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/mock_engine/cart_controller.dart';
import '../../core/mock_engine/contracts/invoice_repository.dart';
import '../../core/mock_engine/invoice_controller.dart';

/// Commercial Non-GST Invoices List Screen.
/// Strictly Non-GST agricultural commercial billing. Zero GSTIN / GST calculations.
class InvoicesListScreen extends ConsumerStatefulWidget {
  const InvoicesListScreen({super.key});

  @override
  ConsumerState<InvoicesListScreen> createState() => _InvoicesListScreenState();
}

class _InvoicesListScreenState extends ConsumerState<InvoicesListScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  String _selectedStatus = 'ALL'; // ALL | PAID | ISSUED | VOIDED
  String _selectedDate = 'ALL'; // ALL | TODAY | THIS_MONTH | LAST_30_DAYS
  String _searchQuery = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    setState(() => _searchQuery = value);
    final meta = ref.read(invoiceMetaProvider);
    if (!meta.isLiveBacked) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      ref.read(invoicesProvider.notifier).loadInvoices(
            searchQuery: value,
            statusFilter: _selectedStatus,
            dateFilter: _selectedDate,
            reset: true,
          );
    });
  }

  void _onStatusSelected(String status) {
    setState(() => _selectedStatus = status);
    final meta = ref.read(invoiceMetaProvider);
    if (!meta.isLiveBacked) return;
    ref.read(invoicesProvider.notifier).loadInvoices(
          searchQuery: _searchQuery,
          statusFilter: status,
          dateFilter: _selectedDate,
          reset: true,
        );
  }

  void _onDateSelected(String dateFilter) {
    setState(() => _selectedDate = dateFilter);
    final meta = ref.read(invoiceMetaProvider);
    if (!meta.isLiveBacked) return;
    ref.read(invoicesProvider.notifier).loadInvoices(
          searchQuery: _searchQuery,
          statusFilter: _selectedStatus,
          dateFilter: dateFilter,
          reset: true,
        );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final invoices = ref.watch(invoicesProvider);
    final cartState = ref.watch(cartProvider);
    final meta = ref.watch(invoiceMetaProvider);
    final notifier = ref.read(invoicesProvider.notifier);

    final totalBilled = notifier.totalBilledAmount;
    final paidCount = notifier.paidCount;
    final pendingCount = notifier.pendingCount;

    // Local filter fallback ONLY when running offline/mock widget tests
    final displayedInvoices = meta.isLiveBacked
        ? invoices
        : invoices.where((inv) {
            if (_selectedStatus == 'PAID' && !inv.isSettled) return false;
            if (_selectedStatus == 'ISSUED' && !inv.isPending) return false;
            if (_selectedStatus == 'VOIDED' && !inv.isVoided) return false;
            if (_searchQuery.trim().isNotEmpty) {
              final q = _searchQuery.toLowerCase();
              final matchesInv = inv.invoiceNumber.toLowerCase().contains(q);
              final matchesOrder = inv.orderCode.toLowerCase().contains(q);
              final matchesItems =
                  inv.items.any((i) => i.productName.toLowerCase().contains(q));
              if (!matchesInv && !matchesOrder && !matchesItems) return false;
            }
            return true;
          }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: YogBottomNavigationBar(
        currentIndex: 3, // Invoices active
        cartItemCount: cartState.itemCount,
        onTap: (index) {
          if (index == 0) {
            context.go('/home');
          } else if (index == 1) {
            context.go('/catalog');
          } else if (index == 2) {
            context.go('/orders');
          } else if (index == 3) {
            // Already here
          } else if (index == 4) {
            context.go('/account');
          }
        },
      ),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F8FC),
        foregroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.primary),
          onPressed: () => context.pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.invoices,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.titleLarge.copyWith(
                fontWeight: FontWeight.w900,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              l10n.nonGstCommercialInvoiceLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelSmall.copyWith(
                color: AppColors.textSecondary,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppColors.primary),
            tooltip: l10n.retryLabel,
            onPressed: () => notifier.refresh(),
          ),
        ],
      ),
      body: YogAmbientBackground(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: () => notifier.refresh(),
            color: AppColors.secondary,
            child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.base),
          children: [
            _buildSummaryCard(
              l10n,
              totalBilled,
              meta.isLiveBacked ? meta.stats.totalCount : invoices.length,
              meta.isLiveBacked ? meta.stats.totalDue : 0,
              pendingCount,
            ),
            const SizedBox(height: AppSpacing.sm),
            _buildFilterPills(
              l10n,
              meta.isLiveBacked ? meta.stats.totalCount : invoices.length,
              paidCount,
              pendingCount,
            ),
            const SizedBox(height: AppSpacing.xs),
            const YogOrangeWaveDivider(),
            const SizedBox(height: AppSpacing.xs),
            _buildSearchBar(l10n),
            const SizedBox(height: AppSpacing.xs),
            _buildDateFilterChips(l10n),
            const SizedBox(height: AppSpacing.sm),

            if (meta.isLoading && displayedInvoices.isEmpty)
              _buildLoadingSkeleton()
            else if (meta.errorMessage != null && displayedInvoices.isEmpty)
              _buildErrorState(l10n, meta, notifier)
            else if (displayedInvoices.isEmpty)
              YogEmptyState(
                title: l10n.noInvoicesFoundLabel,
                message: _searchQuery.isNotEmpty
                    ? l10n.trParams('No invoices match "{query}".', {
                        'query': _searchQuery,
                      })
                    : l10n.tr('No commercial invoices found for the selected filter.'),
                icon: Icons.receipt_long_outlined,
              )
            else ...[
              if (meta.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _buildInlineErrorBanner(l10n, meta.errorMessage!, notifier),
                ),
              ...displayedInvoices
                  .map((inv) => _buildInvoiceCard(context, l10n, inv)),
              if (meta.hasMore)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: YogButton.outline(
                    label: meta.isLoadingMore
                        ? l10n.tr('Loading...')
                        : l10n.tr('Load More Invoices'),
                    onPressed:
                        meta.isLoadingMore ? null : () => notifier.loadMore(),
                  ),
                ),
            ],
            const SizedBox(height: AppSpacing.xxl),
          ],
        ),
        ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(
    AppLocalizations l10n,
    double totalBilled,
    int totalCount,
    double totalDue,
    int pendingCount,
  ) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: pendingCount > 0
              ? const [Color(0xFFC93B4B), Color(0xFF9F1D2C)]
              : const [AppColors.primary, Color(0xFF0E2552)],
        ),
        borderRadius: AppRadius.radiusXl,
        boxShadow: [
          BoxShadow(
            color: pendingCount > 0
                ? const Color(0x26C93B4B)
                : const Color(0x22173B78),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.invoiceTotalLabel,
                  style: AppTypography.labelSmall.copyWith(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '₹${totalBilled.toStringAsFixed(2)}',
                    style: AppTypography.headlineSmall.copyWith(
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      fontSize: 24,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$totalCount ${l10n.invoices}',
                  style: AppTypography.labelSmall.copyWith(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  gradient: pendingCount > 0
                      ? const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFFFFC947), Color(0xFFF5B731)],
                        )
                      : null,
                  color: pendingCount > 0
                      ? null
                      : AppColors.statusSuccessContainer,
                  borderRadius: AppRadius.radiusPill,
                ),
                child: Text(
                  pendingCount > 0
                      ? l10n.trParams('{count} Due', {'count': '$pendingCount'})
                      : l10n.tr('All Settled'),
                  style: AppTypography.labelSmall.copyWith(
                    color: pendingCount > 0
                        ? AppColors.primary
                        : AppColors.onStatusSuccess,
                    fontWeight: FontWeight.w800,
                    fontSize: 10.5,
                  ),
                ),
              ),
              if (totalDue > 0) ...[
                const SizedBox(height: 6),
                Text(
                  '${l10n.outstandingBalanceLabel}: ₹${totalDue.toStringAsFixed(2)}',
                  style: AppTypography.labelSmall.copyWith(
                    color: const Color(0xFFFFE4E6),
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(AppLocalizations l10n) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusPill,
        border: Border.all(color: AppColors.borderSubtle),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08142F68),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        onChanged: _onSearchChanged,
        decoration: InputDecoration(
          hintText: l10n.trParams('Search {label} (INV-...)...', {
            'label': l10n.invoiceNumberLabel,
          }),
          hintStyle: AppTypography.bodySmall.copyWith(
            color: AppColors.textMuted,
            fontSize: 13,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: AppColors.secondary,
            size: 20,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    _onSearchChanged('');
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        ),
      ),
    );
  }

  Widget _buildFilterPills(
    AppLocalizations l10n,
    int totalCount,
    int paidCount,
    int pendingCount,
  ) {
    final filters = [
      {'id': 'ALL', 'label': '${l10n.tr('All')} ($totalCount)'},
      {'id': 'PAID', 'label': '${l10n.translate('status_paid')} ($paidCount)'},
      {'id': 'ISSUED', 'label': '${l10n.translate('status_pending')} ($pendingCount)'},
      {'id': 'VOIDED', 'label': l10n.tr('Voided')},
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((f) {
          final isSelected = _selectedStatus == f['id'];
          return Padding(
            padding: const EdgeInsets.only(right: AppSpacing.xs),
            child: ChoiceChip(
              label: Text(
                f['label']!,
                style: AppTypography.labelSmall.copyWith(
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.textPrimary,
                ),
              ),
              selected: isSelected,
              onSelected: (_) => _onStatusSelected(f['id']!),
              selectedColor: const Color(0xFFFFC947),
              backgroundColor: Colors.white,
              checkmarkColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.radiusPill,
                side: BorderSide(
                  color: isSelected
                      ? const Color(0xFFF5B731)
                      : AppColors.borderSubtle,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildDateFilterChips(AppLocalizations l10n) {
    final dates = [
      {'id': 'ALL', 'label': l10n.tr('All Dates')},
      {'id': 'TODAY', 'label': l10n.tr('Today')},
      {'id': 'THIS_MONTH', 'label': l10n.tr('This Month')},
      {'id': 'LAST_30_DAYS', 'label': l10n.tr('Last 30 Days')},
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: dates.map((d) {
          final selected = _selectedDate == d['id'];
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: FilterChip(
              label: Text(
                d['label']!,
                style: AppTypography.labelSmall.copyWith(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? AppColors.onPrimaryContainer
                      : AppColors.textMuted,
                ),
              ),
              selected: selected,
              onSelected: (_) => _onDateSelected(d['id']!),
              selectedColor: AppColors.surfaceContainerHigh,
              backgroundColor: Colors.white,
              showCheckmark: false,
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildInvoiceCard(
    BuildContext context,
    AppLocalizations l10n,
    CommercialInvoiceEntity inv,
  ) {
    final dateStr = DateFormat('dd MMM yyyy').format(inv.invoiceDate);

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: InkWell(
        onTap: () => context.push('/invoices/${inv.invoiceNumber}'),
        borderRadius: AppRadius.radiusLg,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.base),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      inv.invoiceNumber,
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  _buildStatusBadge(l10n, inv),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${l10n.orderNumberLabel}: ${inv.orderCode} · $dateStr',
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _metricCol(
                      l10n.invoiceTotalLabel,
                      '₹${inv.totalAmount.toStringAsFixed(2)}',
                      AppColors.textPrimary,
                    ),
                  ),
                  Expanded(
                    child: _metricCol(
                      l10n.amountPaidLabel,
                      '₹${inv.amountReceived.toStringAsFixed(2)}',
                      AppColors.onStatusSuccess,
                    ),
                  ),
                  Expanded(
                    child: _metricCol(
                      l10n.outstandingBalanceLabel,
                      '₹${inv.amountDue.toStringAsFixed(2)}',
                      inv.amountDue > 0
                          ? AppColors.statusError
                          : AppColors.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          inv.hasArchivedPdf
                              ? Icons.picture_as_pdf_rounded
                              : Icons.description_outlined,
                          size: 14,
                          color: inv.hasArchivedPdf
                              ? AppColors.onStatusSuccess
                              : AppColors.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            inv.hasArchivedPdf
                                ? l10n.pdfAvailableLabel
                                : l10n.pdfOnDemandLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelSmall.copyWith(
                              color: inv.hasArchivedPdf
                                  ? AppColors.onStatusSuccess
                                  : AppColors.textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '${l10n.previewInvoiceLabel} →',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.secondary,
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
    );
  }

  Widget _buildStatusBadge(AppLocalizations l10n, CommercialInvoiceEntity inv) {
    final bg = inv.isVoided
        ? AppColors.statusErrorContainer
        : inv.isSettled
            ? AppColors.statusSuccessContainer
            : AppColors.statusErrorContainer;
    final fg = inv.isVoided
        ? AppColors.onStatusError
        : inv.isSettled
            ? AppColors.onStatusSuccess
            : AppColors.onStatusError;
    final label = inv.isVoided
        ? l10n.tr('VOIDED')
        : inv.isSettled
            ? l10n.translate('status_paid').toUpperCase()
            : l10n.translate('status_pending').toUpperCase();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.radiusPill,
      ),
      child: Text(
        label,
        style: AppTypography.labelSmall.copyWith(
          color: fg,
          fontWeight: FontWeight.w800,
          fontSize: 10,
        ),
      ),
    );
  }

  Widget _metricCol(String label, String value, Color valueColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.labelSmall.copyWith(
            color: AppColors.textMuted,
            fontSize: 10,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTypography.titleSmall.copyWith(
            color: valueColor,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingSkeleton() {
    return Column(
      children: List.generate(
        3,
        (_) => Container(
          height: 120,
          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: AppRadius.radiusLg,
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState(
    AppLocalizations l10n,
    InvoicesMetaState meta,
    InvoiceNotifier notifier,
  ) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        children: [
          Icon(
            meta.isAuthError ? Icons.lock_outline_rounded : Icons.wifi_off_rounded,
            size: 40,
            color: AppColors.statusError,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            meta.isAuthError
                ? l10n.tr('Session Expired or Unauthorized')
                : l10n.somethingWentWrongLabel,
            style: AppTypography.titleSmall.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.tr(meta.errorMessage ?? 'Unable to load invoices.'),
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall.copyWith(color: AppColors.textMuted),
          ),
          const SizedBox(height: AppSpacing.md),
          YogButton(
            label: meta.isAuthError ? l10n.tr('Sign In') : l10n.retryLabel,
            onPressed: () {
              if (meta.isAuthError) {
                context.go('/welcome');
              } else {
                notifier.refresh();
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildInlineErrorBanner(
    AppLocalizations l10n,
    String message,
    InvoiceNotifier notifier,
  ) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.statusErrorContainer,
        borderRadius: AppRadius.radiusMd,
        border: Border.all(color: AppColors.statusErrorBorder),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.statusError, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.tr(message),
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.onStatusError,
                fontSize: 12,
              ),
            ),
          ),
          TextButton(
            onPressed: () => notifier.refresh(),
            child: Text(l10n.retryLabel),
          ),
        ],
      ),
    );
  }
}
