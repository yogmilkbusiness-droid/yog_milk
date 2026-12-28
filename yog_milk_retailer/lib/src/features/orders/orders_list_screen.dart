import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/design_system/tokens/app_colors.dart';
import '../../core/design_system/tokens/app_radius.dart';
import '../../core/design_system/tokens/app_spacing.dart';
import '../../core/design_system/tokens/app_typography.dart';
import '../../core/design_system/widgets/yog_ambient_background.dart';
import '../../core/design_system/widgets/yog_bottom_navigation_bar.dart';
import '../../core/design_system/widgets/yog_button.dart';
import '../../core/design_system/widgets/yog_empty_state.dart';
import '../../core/mock_engine/cart_controller.dart';
import '../../core/mock_engine/contracts/order_repository.dart';
import '../../core/mock_engine/order_controller.dart';
import '../../core/localization/app_localizations.dart';

/// Orders List & History Screen matching Stitch reference:
/// `yog_milk_orders_list`
class OrdersListScreen extends ConsumerStatefulWidget {
  const OrdersListScreen({super.key});

  @override
  ConsumerState<OrdersListScreen> createState() => _OrdersListScreenState();
}

class _OrdersListScreenState extends ConsumerState<OrdersListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedTab = 'ALL'; // 'ALL' | 'ACTIVE' | 'DELIVERED' | 'CANCELLED'
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final allOrders = ref.watch(ordersProvider);
    final ordersMeta = ref.watch(ordersMetaProvider);
    final cartState = ref.watch(cartProvider);

    final activeCount = allOrders.where((o) => o.isOrderActive).length;
    final deliveredCount = allOrders
        .where((o) => o.orderStatus == OrderLifecycleStatus.delivered)
        .length;
    final cancelledCount = allOrders
        .where((o) => o.orderStatus == OrderLifecycleStatus.cancelled)
        .length;

    // Filter by tab and search
    final filteredOrders = allOrders.where((o) {
      // Tab filter
      if (_selectedTab == 'ACTIVE' && !o.isOrderActive) return false;
      if (_selectedTab == 'DELIVERED' &&
          o.orderStatus != OrderLifecycleStatus.delivered) {
        return false;
      }
      if (_selectedTab == 'CANCELLED' &&
          o.orderStatus != OrderLifecycleStatus.cancelled) {
        return false;
      }

      // Search filter
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchesCode = o.orderCode.toLowerCase().contains(q);
        final matchesItem = o.items.any(
          (item) => item.productName.toLowerCase().contains(q),
        );
        if (!matchesCode && !matchesItem) return false;
      }

      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: YogBottomNavigationBar(
        currentIndex: 2, // Orders active
        cartItemCount: cartState.itemCount,
        onTap: (index) {
          if (index == 0) {
            context.go('/home');
          } else if (index == 1) {
            context.go('/catalog');
          } else if (index == 2) {
            // Already here
          } else if (index == 3) {
            context.push('/invoices');
          } else if (index == 4) {
            context.push('/account');
          }
        },
      ),
      body: YogAmbientBackground(
        child: SafeArea(
          child: Column(
          children: [
            // 1. Light Header with search, amber-orange filter pills, and orange wave
            Container(
              color: Colors.transparent,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.base,
                AppSpacing.base,
                AppSpacing.base,
                AppSpacing.xs,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.tr('Your Orders'),
                              style: AppTypography.headlineMedium.copyWith(
                                fontWeight: FontWeight.w900,
                                fontSize: 24,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              l10n.tr('Fresh milk sent every morning'),
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Search Bar
                  Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: AppRadius.radiusPill,
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (val) {
                        setState(() => _searchQuery = val);
                      },
                      decoration: InputDecoration(
                        hintText: l10n.tr('Search by Order Code (e.g. YM-2026-...)'),
                        hintStyle: AppTypography.bodySmall.copyWith(
                          color: AppColors.textMuted,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: AppColors.textMuted,
                          size: 20,
                        ),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  // Segment Filter Tabs
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildTabChip('ALL', l10n.tr('All'), allOrders.length),
                        _buildTabChip('ACTIVE', l10n.tr('Active'), activeCount),
                        _buildTabChip('DELIVERED', l10n.tr('Delivered'), deliveredCount),
                        _buildTabChip('CANCELLED', l10n.tr('Cancelled'), cancelledCount),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const YogOrangeWaveDivider(),

            // 2. Orders List
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => ref.read(ordersProvider.notifier).loadOrders(),
                child: ordersMeta.isLoading && allOrders.isEmpty
                    ? ListView.builder(
                        padding: const EdgeInsets.all(AppSpacing.base),
                        itemCount: 3,
                        itemBuilder: (_, _) => Container(
                          height: 132,
                          margin: const EdgeInsets.only(bottom: AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainerLow,
                            borderRadius: AppRadius.radiusXl,
                            border: Border.all(color: AppColors.borderSubtle),
                          ),
                        ),
                      )
                    : ordersMeta.errorMessage != null && allOrders.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        children: [
                          YogEmptyState(
                            title: l10n.tr('Unable to Load Orders'),
                            message: l10n.tr(ordersMeta.errorMessage!),
                            icon: Icons.cloud_off_rounded,
                            actionLabel: l10n.tr('Retry'),
                            onAction: () =>
                                ref.read(ordersProvider.notifier).loadOrders(),
                          ),
                        ],
                      )
                    : filteredOrders.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        children: [
                          YogEmptyState(
                            title: l10n.tr('No Orders Found'),
                            message: _searchQuery.isNotEmpty
                                ? l10n.trParams('No orders match "{query}".', {
                                    'query': _searchQuery,
                                  })
                                : l10n.trParams(
                                    'You have no {tab} orders currently.',
                                    {'tab': l10n.tr(_selectedTab).toLowerCase()},
                                  ),
                            icon: Icons.receipt_long_outlined,
                            actionLabel: l10n.tr('Browse Morning Catalog'),
                            onAction: () => context.go('/catalog'),
                          ),
                        ],
                      )
                    : AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        switchInCurve: Curves.easeOut,
                        child: ListView.builder(
                          key: ValueKey('$_selectedTab|$_searchQuery'),
                          padding: const EdgeInsets.all(AppSpacing.base),
                          itemCount: filteredOrders.length,
                          itemBuilder: (context, index) {
                            final order = filteredOrders[index];
                            return _buildOrderCard(context, order);
                          },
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

  Widget _buildTabChip(String tabKey, String label, int count) {
    final isSelected = _selectedTab == tabKey;

    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xs),
      child: InkWell(
        onTap: () {
          setState(() => _selectedTab = tabKey);
        },
        borderRadius: AppRadius.radiusPill,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            gradient: isSelected
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFFC947), Color(0xFFF5B731)],
                  )
                : null,
            color: isSelected ? null : Colors.white,
            borderRadius: AppRadius.radiusPill,
            border: Border.all(
              color: isSelected
                  ? const Color(0xFFF5B731)
                  : AppColors.borderSubtle,
            ),
          ),
          child: Row(
            children: [
              Text(
                label,
                style: AppTypography.labelSmall.copyWith(
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.textSecondary,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.7)
                      : const Color(0xFFFFF6D6),
                  borderRadius: AppRadius.radiusPill,
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrderCard(BuildContext context, OrderEntity order) {
    final l10n = AppLocalizations.of(context);
    final isPaymentPending =
        order.paymentStatus == PaymentLifecycleStatus.pending;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isPaymentPending
              ? AppColors.statusWarningBorder
              : AppColors.borderSubtle,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A142F68),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Order Code, Copy Icon, Date
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        order.orderCode,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleMedium.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      icon: const Icon(
                        Icons.content_copy_rounded,
                        size: 15,
                        color: AppColors.textMuted,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: order.orderCode));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              l10n.trParams('Order code {code} copied!', {
                                'code': order.orderCode,
                              }),
                            ),
                            duration: const Duration(seconds: 1),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  const Icon(
                    Icons.schedule_rounded,
                    size: 13,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${order.orderDate.day}/${order.orderDate.month}/${order.orderDate.year}',
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // Row 2: 3 DISTINCT STATUS CHIPS (Never merged)
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              // 1. Order Status Chip
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerHigh,
                  borderRadius: AppRadius.radiusPill,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: AppColors.secondary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      l10n.statusLabel(order.orderStatusLabel),
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Payment Status Chip
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isPaymentPending
                      ? AppColors.statusWarningContainer
                      : AppColors.statusSuccessContainer,
                  borderRadius: AppRadius.radiusPill,
                  border: Border.all(
                    color: isPaymentPending
                        ? AppColors.statusWarningBorder
                        : AppColors.statusSuccessBorder,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '₹ ',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: isPaymentPending
                            ? AppColors.onStatusWarning
                            : AppColors.onStatusSuccess,
                      ),
                    ),
                    Text(
                      l10n.statusLabel(order.paymentStatusLabel),
                      style: AppTypography.labelSmall.copyWith(
                        color: isPaymentPending
                            ? AppColors.onStatusWarning
                            : AppColors.onStatusSuccess,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),

              // 3. Delivery Status Chip
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: AppRadius.radiusPill,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('🚚 ', style: TextStyle(fontSize: 10)),
                    Text(
                      l10n.statusLabel(order.deliveryStatusLabel),
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: AppSpacing.base),

          // Row 3: Product Thumbnails & Summary
          Row(
            children: [
              ...order.items.take(3).map((item) {
                return Container(
                  margin: const EdgeInsets.only(right: AppSpacing.xs),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.water_drop_rounded,
                        size: 14,
                        color: AppColors.secondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '×${item.quantity}',
                        style: AppTypography.labelSmall.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                );
              }),
              if (order.items.length > 3)
                Text(
                  l10n.trParams('+{count} more', {
                    'count': '${order.items.length - 3}',
                  }),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 10,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // Row 4: Total & Action Buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.trParams('{items} items · {units} units', {
                        'items': '${order.items.length}',
                        'units': '${order.totalUnits}',
                      }),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.textMuted,
                        fontSize: 10,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '₹${order.totalPayable.toStringAsFixed(2)}',
                        style: AppTypography.titleMedium.copyWith(
                          fontWeight: FontWeight.w900,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton(
                    onPressed: () {
                      context.push('/orders/${order.id}');
                    },
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.textPrimary,
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      side: const BorderSide(color: AppColors.borderSubtle),
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppRadius.radiusPill,
                      ),
                    ),
                    child: Text(
                      l10n.tr('Details'),
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        context.push('/orders/${order.id}/tracking');
                      },
                      borderRadius: AppRadius.radiusPill,
                      child: Ink(
                        height: 34,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFFFC947), Color(0xFFF5B731)],
                          ),
                          borderRadius: AppRadius.radiusPill,
                        ),
                        child: Center(
                          child: Text(
                            l10n.tr('Track'),
                            style: AppTypography.labelSmall.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
