import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/supabase/supabase_config.dart';
import '../../core/design_system/tokens/app_colors.dart';
import '../../core/design_system/tokens/app_radius.dart';
import '../../core/design_system/tokens/app_spacing.dart';
import '../../core/design_system/tokens/app_typography.dart';
import '../../core/design_system/widgets/yog_widgets.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/localization/locale_controller.dart';
import '../../core/mock_engine/auth_controller.dart';
import '../../core/mock_engine/cart_controller.dart';
import '../../core/mock_engine/catalog_controller.dart';
import '../../core/mock_engine/mock_schedule_repository.dart';
import '../../core/mock_engine/contracts/catalog_repository.dart';
import '../../core/mock_engine/contracts/invoice_repository.dart';
import '../../core/mock_engine/contracts/notification_repository.dart';
import '../../core/mock_engine/contracts/order_repository.dart';
import '../../core/mock_engine/invoice_controller.dart';
import '../../core/mock_engine/notification_controller.dart';
import '../../core/mock_engine/order_controller.dart';
import '../catalog/widgets/quick_add_sheet.dart';
import '../catalog/widgets/reorder_review_sheet.dart';

/// Main Home Dashboard matching Stitch references:
/// - yog_milk_home_ordering_open
/// - yog_milk_home_ordering_closed
/// - yog_milk_home_payment_pending
/// - yog_milk_customer_home_order
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _bottomNavIndex = 0;
  String _selectedCategorySlug = 'cow-milk';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final currentLocale = ref.watch(localeControllerProvider);
    final authState = ref.watch(authControllerProvider);
    final scheduleState = ref.watch(scheduleProvider);
    final cartState = ref.watch(cartProvider);
    final catalogState = ref.watch(catalogProvider);
    final orders = ref.watch(ordersProvider);
    final invoices = ref.watch(invoicesProvider);
    final notifications = ref.watch(notificationsProvider);
    final unreadNotifs = notifications.where((n) => !n.isRead).length;

    final retailer = authState.profile;
    final shopName = retailer?.businessName ?? 'Om Sai Dairy & Sweets';
    final ownerName = retailer?.ownerName ?? 'Ramesh Patil';
    final area = retailer?.area ?? 'Kothrud, Pune';

    final blockingOrder = orders.cast<OrderEntity?>().firstWhere(
      (o) =>
          o?.paymentStatus == PaymentLifecycleStatus.pending &&
          o?.orderStatus != OrderLifecycleStatus.cancelled,
      orElse: () => null,
    );
    final hasOrderPendingDebt = blockingOrder != null;
    final hasPendingBlock =
        (retailer?.hasPendingPaymentBlock ?? hasOrderPendingDebt) ||
        hasOrderPendingDebt;

    final activeOrders = orders.where((o) => o.isOrderActive).toList();
    final usualOrder = orders.cast<OrderEntity?>().firstWhere(
      (o) => o?.orderStatus == OrderLifecycleStatus.delivered,
      orElse: () =>
          orders.isNotEmpty &&
              orders.first.orderStatus != OrderLifecycleStatus.cancelled
          ? orders.first
          : null,
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (cartState.itemCount > 0)
            _buildOrderSummaryBar(context, l10n, cartState),
          YogBottomNavigationBar(
            currentIndex: _bottomNavIndex,
            cartItemCount: cartState.itemCount,
            onTap: (index) {
              setState(() => _bottomNavIndex = index);
              if (index == 1) {
                context.push('/catalog');
              } else if (index == 2) {
                context.push('/orders');
              } else if (index == 3) {
                context.push('/invoices');
              } else if (index == 4) {
                context.push('/account');
              }
            },
          ),
        ],
      ),
      body: YogAmbientBackground(
        child: RefreshIndicator(
          onRefresh: () async {
            await Future.wait([
              ref.read(catalogProvider.notifier).refresh(),
              ref.read(scheduleProvider.notifier).refreshSchedule(),
            ]);
          },
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              // 1. Curved Navy Header (Logo, Shop, Actions, Greeting, Next Run)
              _buildNavyHeader(
                context,
                l10n,
                shopName,
                ownerName,
                area,
                currentLocale,
                cartState.itemCount,
                unreadNotifs,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.base,
                  AppSpacing.md,
                  AppSpacing.base,
                  AppSpacing.base,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [

            // 2. Rule 4.1: Operational Ordering Gate Banner (Shown only when CLOSED)
            if (!scheduleState.isWindowOpen) ...[
              OperationalGateBanner(
                isOpen: scheduleState.isWindowOpen,
                closesAtTime: scheduleState.closesAtDisplay,
                nextOpenTime: scheduleState.nextOpenDisplay,
                closedReason:
                    scheduleState.closureReason ?? scheduleState.errorMessage,
                exceptionName: scheduleState.exceptionName,
                onInfoTap: () {
                  _showScheduleInfoDialog(context, scheduleState);
                },
              ),
              const SizedBox(height: AppSpacing.sm),
            ],

            // 3. Pending Payment Restriction Notice (When Active)
            if (hasPendingBlock) ...[
              PendingPaymentAlertCard(
                orderCode: blockingOrder?.orderCode ?? 'YM-2026-8841',
                pendingAmount: blockingOrder?.totalPayable ?? 2450.00,
                paymentMethod: 'Cash on Delivery (COD)',
                onViewOrder: () {
                  if (blockingOrder != null) {
                    context.push('/orders/${blockingOrder.id}');
                  } else {
                    context.push('/payments');
                  }
                },
              ),
              const SizedBox(height: AppSpacing.md),
            ],

            // 4. Product Announcements & Daily Notice
            _buildAnnouncementBanner(l10n),
            const SizedBox(height: AppSpacing.lg),

            // 5. Reorder Last Order ("Order Usual")
            _buildOrderUsualCard(
              l10n,
              usualOrder,
              scheduleState.isWindowOpen,
              hasPendingBlock,
            ),
            const SizedBox(height: AppSpacing.lg),

            // 6. Product Categories
            _buildCategoriesSection(l10n, catalogState),
            const SizedBox(height: AppSpacing.lg),

            // 7. Quick Add / Frequently Purchased Products
            _buildQuickAddSection(l10n, catalogState, scheduleState.isWindowOpen),
            const SizedBox(height: AppSpacing.lg),

            // 8. Current Orders Status
            _buildCurrentOrdersSection(l10n, activeOrders),
            const SizedBox(height: AppSpacing.lg),

            // 9. Recent Commercial Invoices (Non-GST Rule 4.5)
            _buildRecentInvoicesSection(l10n, invoices),
            const SizedBox(height: AppSpacing.lg),

            // 10. Operational Notifications Feed
            _buildNotificationsSection(l10n, notifications),
            const SizedBox(height: AppSpacing.lg),

            // 11. Interactive Prototype Simulation Controls (debug/offline only)
            if (kDebugMode && !SupabaseBootstrap.isInitialized) ...[
              _buildPrototypeSimulationDesk(
                l10n,
                scheduleState,
                hasPendingBlock,
                blockingOrder,
              ),
              const SizedBox(height: AppSpacing.xxl),
            ] else
              const SizedBox(height: AppSpacing.lg),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrderSummaryBar(
    BuildContext context,
    AppLocalizations l10n,
    CartState cartState,
  ) {
    final totalCrates = cartState.items.fold<int>(
      0,
      (sum, item) => sum + item.crateCount,
    );

    return Container(
      color: Colors.transparent,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.base,
        AppSpacing.xs,
        AppSpacing.base,
        AppSpacing.xs,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.push('/cart'),
          borderRadius: AppRadius.radiusXl,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: AppRadius.radiusXl,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x24173B78),
                  blurRadius: 16,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.tr('Order Summary'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleSmall.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        l10n.trParams(
                          '{items} items ({crates} crates)',
                          {
                            'items': '${cartState.totalUnits}',
                            'crates': '$totalCrates',
                          },
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelSmall.copyWith(
                          color: AppColors.borderSubtle,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFFFC947), Color(0xFFF5B731)],
                    ),
                    borderRadius: AppRadius.radiusPill,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '₹${cartState.subtotal.toStringAsFixed(2)}',
                        style: AppTypography.labelLarge.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.primary,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavyHeader(
    BuildContext context,
    AppLocalizations l10n,
    String shopName,
    String ownerName,
    String area,
    Locale currentLocale,
    int cartItemCount,
    int unreadNotifs,
  ) {
    final displayGreeting = l10n.greeting(ownerName);
    final isDarkSky = YogDynamicSkyHeader.isDarkSky(DateTime.now());
    final headerTextColor =
        isDarkSky ? Colors.white : const Color(0xFF173B78);
    final headerSubTextColor = isDarkSky
        ? Colors.white.withValues(alpha: 0.85)
        : const Color(0xFF5A6B86);

    return YogDynamicSkyHeader(
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.base,
            AppSpacing.sm,
            AppSpacing.base,
            34,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top row: Untouched YogMilk Logo, Shop Name & Area, Language, Bell, Bag
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.9),
                        width: 1.2,
                      ),
                    ),
                    child: Image.asset(
                      'assets/images/yog_milk_logo_transparent.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shopName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.titleMedium.copyWith(
                            fontWeight: FontWeight.w800,
                            color: headerTextColor,
                          ),
                        ),
                        Row(
                          children: [
                            Icon(
                              Icons.location_on_outlined,
                              size: 12,
                              color: headerSubTextColor,
                            ),
                            const SizedBox(width: 2),
                            Flexible(
                              child: Text(
                                area,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelSmall.copyWith(
                                  color: headerSubTextColor,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  _buildLanguageMenu(currentLocale),
                  const SizedBox(width: 6),
                  _buildHeaderActionSquare(
                    icon: Icons.notifications_outlined,
                    badgeCount: unreadNotifs,
                    tooltip: l10n.tr('Notifications'),
                    onTap: () => context.push('/notifications'),
                  ),
                  const SizedBox(width: 6),
                  _buildHeaderActionSquare(
                    icon: Icons.shopping_bag_outlined,
                    badgeCount: cartItemCount,
                    tooltip: l10n.tr('Morning Basket'),
                    onTap: () => context.push('/cart'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Greeting Section over dynamic sky
              Text(
                displayGreeting,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.displaySmall.copyWith(
                  fontFamily: AppTypography.fontHeading,
                  fontWeight: FontWeight.w800,
                  fontSize: 23,
                  height: 1.2,
                  letterSpacing: -0.3,
                  color: headerTextColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderActionSquare({
    required IconData icon,
    required int badgeCount,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: Colors.white,
          shape: const CircleBorder(
            side: BorderSide(color: AppColors.borderSubtle),
          ),
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: Tooltip(
              message: tooltip,
              child: SizedBox(
                width: 38,
                height: 38,
                child: Icon(icon, color: AppColors.textPrimary, size: 19),
              ),
            ),
          ),
        ),
        if (badgeCount > 0)
          Positioned(
            top: -2,
            right: -2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              decoration: const BoxDecoration(
                color: AppColors.brandOrange,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$badgeCount',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAnnouncementBanner(AppLocalizations l10n) {
    return YogEntrance(
      child: InkWell(
        onTap: () => context.push('/catalog'),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.base,
            vertical: 14,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF6D6),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFF3E4AF)),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 48,
                height: 48,
                child: CustomPaint(
                  painter: const _HomeDashedCirclePainter(
                    color: Color(0xFFD6B966),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.local_shipping_outlined,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.tr('Next run 5:30 AM'),
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: const Color(0xFF1F2B3E),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.tr('Order by 5:00 PM'),
                      style: AppTypography.bodySmall.copyWith(
                        color: const Color(0xFF6B5D38),
                        fontSize: 11.5,
                      ),
                    ),
                    Text(
                      l10n.tr('Chilled at 4°C'),
                      style: AppTypography.bodySmall.copyWith(
                        color: const Color(0xFF6B5D38),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrderUsualCard(
    AppLocalizations l10n,
    OrderEntity? usualOrder,
    bool isWindowOpen,
    bool hasPendingBlock,
  ) {
    if (usualOrder == null) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.base),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.history_rounded,
                  color: AppColors.secondary,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  l10n.tr('Order Usual (Repeat Last Order)'),
                  style: AppTypography.titleSmall.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.tr('No past orders yet. Browse fresh YogMilk to start ordering.'),
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.storefront_rounded, size: 18),
                label: Text(l10n.browseCatalog),
                onPressed: () => context.push('/catalog'),
              ),
            ),
          ],
        ),
      );
    }

    final formattedOrderDate =
        '${usualOrder.orderDate.day.toString().padLeft(2, '0')}/${usualOrder.orderDate.month.toString().padLeft(2, '0')}/${usualOrder.orderDate.year}';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderSubtle),
        boxShadow: const [
          BoxShadow(
            color: Color(0x062B2118),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  l10n.tr('Order Usual'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleSmall.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF6D6),
                  borderRadius: AppRadius.radiusPill,
                ),
                child: Text(
                  usualOrder.orderCode,
                  style: AppTypography.labelSmall.copyWith(
                    color: const Color(0xFF8D6E1F),
                    fontWeight: FontWeight.w700,
                    fontFamily: 'monospace',
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          ...usualOrder.items.take(3).map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    '${item.productName} - ${item.quantity} (${item.crateCount} ${l10n.crates})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  '₹${usualOrder.totalPayable.toStringAsFixed(2)}',
                  style: AppTypography.headlineSmall.copyWith(
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                    fontSize: 20,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: isWindowOpen && !hasPendingBlock
                      ? const Color(0xFFE6F0EC)
                      : const Color(0xFFE6F0EC),
                  foregroundColor: isWindowOpen && !hasPendingBlock
                      ? AppColors.primary
                      : const Color(0xFF64756F),
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  side: BorderSide.none,
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadius.radiusPill,
                  ),
                ),
                onPressed: isWindowOpen && !hasPendingBlock
                    ? () {
                        ReorderReviewSheet.show(context, pastOrder: usualOrder);
                      }
                    : null,
                child: Text(
                  isWindowOpen && !hasPendingBlock
                      ? l10n.tr('1-Tap Reorder')
                      : !isWindowOpen
                      ? l10n.orderingClosed
                      : l10n.tr('Pay Old Bill First'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCategoriesSection(
    AppLocalizations l10n,
    CatalogState catalogState,
  ) {
    final categories = catalogState.retailerCategories;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                l10n.tr('Product Categories'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleMedium.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            InkWell(
              onTap: () => context.push('/catalog'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                child: Text(
                  l10n.tr('View All →'),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.secondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (catalogState.isLoading && categories.isEmpty)
          SizedBox(
            height: 42,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 4,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
              itemBuilder: (_, _) => Container(
                width: 108,
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: AppRadius.radiusPill,
                ),
              ),
            ),
          )
        else if (categories.isEmpty)
          Text(
            catalogState.errorMessage != null
                ? l10n.tr('Categories unavailable right now.')
                : l10n.tr('No categories available.'),
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          )
        else
          SizedBox(
            height: 42,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (_, i) => const SizedBox(width: AppSpacing.sm),
              itemBuilder: (context, index) {
                final cat = categories[index];
                final isSelected = cat.slug == _selectedCategorySlug;
                final isBuffalo = cat.name.toLowerCase().contains('buffalo');
                return YogCategoryChip(
                  title: l10n.categoryLabel(cat.name),
                  isSelected: isSelected,
                  icon: isBuffalo
                      ? Icons.local_drink_rounded
                      : Icons.water_drop_rounded,
                  onTap: () {
                    setState(() => _selectedCategorySlug = cat.slug);
                    context.push('/catalog?category=${cat.slug}');
                  },
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildQuickAddSection(
    AppLocalizations l10n,
    CatalogState catalogState,
    bool isOrderingOpen,
  ) {
    final cartState = ref.watch(cartProvider);
    final cartNotifier = ref.read(cartProvider.notifier);
    final availableList = catalogState.retailerProducts
        .where((p) => p.isAvailable)
        .take(3)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                l10n.tr('Quick Add · Popular Items'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleMedium.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            InkWell(
              onTap: isOrderingOpen ? () => QuickAddSheet.show(context) : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                child: Text(
                  isOrderingOpen ? l10n.tr('More Items →') : l10n.orderingClosed,
                  style: AppTypography.labelSmall.copyWith(
                    color: isOrderingOpen
                        ? AppColors.secondary
                        : AppColors.textMuted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (catalogState.isLoading && catalogState.products.isEmpty)
          Column(
            children: List.generate(
              2,
              (_) => Container(
                height: 120,
                margin: const EdgeInsets.only(bottom: AppSpacing.md),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: AppRadius.radiusLg,
                  border: Border.all(color: AppColors.borderSubtle),
                ),
              ),
            ),
          )
        else if (catalogState.errorMessage != null &&
            catalogState.products.isEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpacing.base),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: AppRadius.radiusLg,
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.tr(catalogState.errorMessage!),
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.statusError,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                YogButton(
                  label: l10n.tr('Retry Catalogue'),
                  isFullWidth: false,
                  height: 36,
                  onPressed: () => ref.read(catalogProvider.notifier).refresh(),
                ),
              ],
            ),
          )
        else if (availableList.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Text(
              l10n.tr('No products available right now. Pull down to refresh.'),
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int i = 0; i < availableList.length; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpacing.md),
                  SizedBox(
                    width: (MediaQuery.sizeOf(context).width -
                            (AppSpacing.base * 2) -
                            AppSpacing.md) /
                        2,
                    child: _buildQuickAddGridItem(
                      context: context,
                      l10n: l10n,
                      prod: availableList[i],
                      currentQty: cartState.getQuantity(availableList[i].id),
                      isOrderingOpen: isOrderingOpen,
                      onTap: () =>
                          context.push('/catalog/${availableList[i].id}'),
                      onQuantityChanged: (newQty) =>
                          cartNotifier.setQuantity(availableList[i], newQty),
                      onQuickAdd: () =>
                          cartNotifier.addCrate(availableList[i]),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildCurrentOrdersSection(
    AppLocalizations l10n,
    List<OrderEntity> activeOrders,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                l10n.tr('Current Orders'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleMedium.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            GestureDetector(
              onTap: () => context.push('/orders'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                child: Text(
                  l10n.tr('View All Orders'),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.secondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (activeOrders.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Row(
              children: [
                const Icon(
                  Icons.receipt_long_outlined,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.tr('No active orders right now. Orders you place will show here.'),
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          ...activeOrders.take(2).map((order) {
            final summary = order.items
                .map((it) => '${it.productName} (${it.quantity})')
                .join(', ');
            final dt = order.orderDate;
            final formattedDate =
                '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} · ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: YogOrderCard(
                orderCode: order.orderCode,
                formattedDate: formattedDate,
                orderStatus: order.orderStatusLabel.toUpperCase(),
                paymentStatus: order.paymentStatusLabel.toUpperCase(),
                itemsSummary: summary,
                totalAmount: order.totalPayable,
                paymentMethod: order.paymentMethod == 'COD'
                    ? 'Cash on Delivery (COD)'
                    : 'Paid Online',
                onViewDetails: () {
                  context.push('/orders/${order.id}');
                },
              ),
            );
          }),
      ],
    );
  }

  Widget _buildRecentInvoicesSection(
    AppLocalizations l10n,
    List<CommercialInvoiceEntity> invoices,
  ) {
    if (invoices.isEmpty) return const SizedBox.shrink();
    final firstInv = invoices.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                l10n.tr('Recent Bills (Non-GST)'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleMedium.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            InkWell(
              onTap: () => context.push('/invoices'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                child: Text(
                  l10n.tr('View All'),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.secondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        YogInvoiceCard(
          invoiceNumber: firstInv.invoiceNumber,
          orderCode: firstInv.orderCode,
          invoiceDate:
              '${firstInv.invoiceDate.day.toString().padLeft(2, '0')}/${firstInv.invoiceDate.month.toString().padLeft(2, '0')}/${firstInv.invoiceDate.year}',
          totalAmount: firstInv.totalAmount,
          paymentStatus: firstInv.paymentStatus == PaymentLifecycleStatus.paid
              ? 'Paid'
              : 'COD Pending',
          onDownloadPdf: () {
            context.push('/invoices/${firstInv.invoiceNumber}/preview');
          },
        ),
      ],
    );
  }

  Widget _buildNotificationsSection(
    AppLocalizations l10n,
    List<NotificationEntity> notifications,
  ) {
    final recentNotifs = notifications.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                l10n.tr('Recent Alerts & Updates'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleMedium.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            InkWell(
              onTap: () => context.push('/notifications'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                child: Text(
                  l10n.tr('View All'),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.secondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        ...recentNotifs.map(
          (n) => YogNotificationTile(
            title: n.title,
            message: n.body,
            timestamp: _formatTime(l10n, n.timestamp),
            type: n.category == NotificationCategory.ordersAndDelivery
                ? NotificationType.order
                : n.category == NotificationCategory.billing
                ? NotificationType.payment
                : NotificationType.announcement,
            isRead: n.isRead,
            onTap: () => context.push('/notifications'),
          ),
        ),
      ],
    );
  }

  String _formatTime(AppLocalizations l10n, DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 60) {
      return l10n.trParams('{n}m ago', {'n': '${diff.inMinutes}'});
    }
    if (diff.inHours < 24) {
      return l10n.trParams('{n}h ago', {'n': '${diff.inHours}'});
    }
    return l10n.trParams('{n}d ago', {'n': '${diff.inDays}'});
  }

  Widget _buildPrototypeSimulationDesk(
    AppLocalizations l10n,
    ScheduleState scheduleState,
    bool hasPendingBlock,
    OrderEntity? blockingOrder,
  ) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    l10n.tr('Demo Testing Controls'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.titleSmall.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: AppRadius.radiusPill,
                  ),
                  child: Text(
                    l10n.tr('TEST MODE'),
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.onPrimary,
                      fontSize: 9,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: AppSpacing.md),
            if (!scheduleState.isLiveBacked)
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  l10n.tr('Ordering Hours Open / Closed'),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  scheduleState.isWindowOpen
                      ? l10n.tr('Open now (07:00 AM - 05:00 PM)')
                      : l10n.tr('Closed now (New orders paused)'),
                  style: const TextStyle(fontSize: 10),
                ),
                value: scheduleState.isWindowOpen,
                onChanged: (val) {
                  ref.read(scheduleProvider.notifier).toggleWindow(val);
                },
              ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(
                l10n.tr('Unpaid Bill Block'),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                hasPendingBlock
                    ? l10n.trParams(
                        'Active: Unpaid bill {code} (₹{amount})',
                        {
                          'code': blockingOrder?.orderCode ?? 'YM-2026-8841',
                          'amount':
                              (blockingOrder?.totalPayable ?? 2450.00).toStringAsFixed(2),
                        },
                      )
                    : l10n.tr('Clear: No pending bills'),
                style: const TextStyle(fontSize: 10),
              ),
              value: hasPendingBlock,
              onChanged: (val) {
                ref
                    .read(authControllerProvider.notifier)
                    .setPendingPaymentBlock(val);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageMenu(Locale currentLocale) {
    return PopupMenuButton<String>(
      icon: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: AppRadius.radiusPill,
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Text(
          currentLocale.languageCode.toUpperCase(),
          style: AppTypography.labelSmall.copyWith(
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            fontSize: 11,
          ),
        ),
      ),
      onSelected: (code) {
        ref.read(localeControllerProvider.notifier).setLanguageCode(code);
      },
      itemBuilder: (context) => const [
        PopupMenuItem(value: 'en', child: Text('English (Default)')),
        PopupMenuItem(value: 'hi', child: Text('हिंदी (Hindi)')),
        PopupMenuItem(value: 'mr', child: Text('मराठी (Marathi)')),
      ],
    );
  }

  void _showScheduleInfoDialog(BuildContext context, ScheduleState schedule) {
    final l10n = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.tr('Automated Ordering Schedule')),
        content: Text(
          l10n.tr(
            'Operating Window: 07:00 to 17:00 IST daily.\n\nAll bulk orders submitted during this window are chilled and dispatched for morning arrival before 06:00 AM.',
          ),
          style: AppTypography.bodySmall,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.tr('Understood')),
          ),
        ],
      ),
    );
  }
  Widget _buildQuickAddGridItem({
    required BuildContext context,
    required AppLocalizations l10n,
    required ProductEntity prod,
    required int currentQty,
    required bool isOrderingOpen,
    required VoidCallback onTap,
    required ValueChanged<int> onQuantityChanged,
    required VoidCallback onQuickAdd,
  }) {
    final crates = prod.unitsPerCrate > 0 ? currentQty ~/ prod.unitsPerCrate : 0;
    final loose = prod.unitsPerCrate > 0 ? currentQty % prod.unitsPerCrate : 0;
    final crateText = currentQty == 0
        ? '${prod.unitsPerCrate} ${l10n.tr('units')}/${l10n.crate}'
        : crates > 0 && loose > 0
            ? '$crates ${crates == 1 ? l10n.crate : l10n.crates} + $loose ${l10n.tr('loose')}'
            : crates > 0
                ? '$crates ${crates == 1 ? l10n.crate : l10n.crates}'
                : '$loose ${l10n.tr('loose')}';

    final specParts = <String>[
      '${prod.fatPercentage.toStringAsFixed(1)}% fat',
      '${prod.snfPercentage.toStringAsFixed(1)}% SNF',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Column(
            children: [
              (prod.imageUrl != null && prod.imageUrl!.isNotEmpty)
                  ? Container(
                      width: 112,
                      height: 112,
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFF4CC),
                        shape: BoxShape.circle,
                      ),
                      child: CustomPaint(
                        painter: const _HomeDashedCirclePainter(
                          color: Color(0xFFE0C56E),
                        ),
                        child: ClipOval(
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: CachedNetworkImage(
                              imageUrl: prod.imageUrl!,
                              fit: BoxFit.contain,
                              placeholder: (_, _) => YogDairyIllustration(
                                variant: _resolveProductIllustration(prod),
                                size: 96,
                              ),
                              errorWidget: (_, _, _) => YogDairyIllustration(
                                variant: _resolveProductIllustration(prod),
                                size: 96,
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                  : YogDairyIllustration(
                      variant: _resolveProductIllustration(prod),
                      size: 112,
                    ),
              const SizedBox(height: 10),
              Text(
                prod.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleSmall.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  height: 1.25,
                  color: AppColors.textPrimary,
                ),
              ),
              if (specParts.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  specParts.join(', '),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                '₹${prod.wholesalePrice.toStringAsFixed(2)}',
                textAlign: TextAlign.center,
                style: AppTypography.titleMedium.copyWith(
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                crateText,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelSmall.copyWith(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          height: 38,
          decoration: BoxDecoration(
            color: const Color(0xFFE6F0EC),
            borderRadius: AppRadius.radiusPill,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: isOrderingOpen && currentQty > 0
                    ? () => onQuantityChanged(currentQty - 1)
                    : null,
                borderRadius: AppRadius.radiusPill,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Icon(
                    Icons.remove_rounded,
                    size: 16,
                    color: isOrderingOpen && currentQty > 0
                        ? AppColors.primary
                        : AppColors.textMuted,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '$currentQty',
                  style: AppTypography.labelLarge.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              InkWell(
                onTap: isOrderingOpen
                    ? () => currentQty == 0
                        ? onQuickAdd()
                        : onQuantityChanged(currentQty + 1)
                    : null,
                borderRadius: AppRadius.radiusPill,
                child: Container(
                  width: 34,
                  height: 34,
                  margin: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: isOrderingOpen
                        ? AppColors.primary
                        : AppColors.surfaceDisabled,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    size: 18,
                    color: isOrderingOpen ? Colors.white : AppColors.textDisabled,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  YogDairyIllustrationVariant _resolveProductIllustration(ProductEntity prod) {
    final lower = '${prod.name} ${prod.categoryName}'.toLowerCase();
    if (lower.contains('buffalo')) {
      return YogDairyIllustrationVariant.buffaloMilk;
    }
    if (lower.contains('ghee') || lower.contains('butter')) {
      return YogDairyIllustrationVariant.milkGlassPour;
    }
    if (lower.contains('cow')) {
      return YogDairyIllustrationVariant.cowMilk;
    }
    return YogDairyIllustrationVariant.milkBottle;
  }
}

class _HomeDashedCirclePainter extends CustomPainter {
  final Color color;

  const _HomeDashedCirclePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    final radius = math.min(size.width, size.height) / 2 - 1;
    final center = Offset(size.width / 2, size.height / 2);
    const dashCount = 28;
    const sweepPerStep = (2 * math.pi) / dashCount;

    for (int i = 0; i < dashCount; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        i * sweepPerStep,
        sweepPerStep * 0.58,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HomeDashedCirclePainter oldDelegate) =>
      oldDelegate.color != color;
}
