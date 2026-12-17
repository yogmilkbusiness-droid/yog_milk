import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/design_system/tokens/app_colors.dart';
import '../../core/design_system/tokens/app_radius.dart';
import '../../core/design_system/tokens/app_spacing.dart';
import '../../core/design_system/tokens/app_typography.dart';
import '../../core/design_system/widgets/yog_ambient_background.dart';
import '../../core/design_system/widgets/yog_bottom_navigation_bar.dart';
import '../../core/design_system/widgets/yog_dairy_artwork.dart';
import '../../core/design_system/widgets/yog_empty_state.dart';
import '../../core/design_system/widgets/yog_product_card.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/mock_engine/auth_controller.dart';
import '../../core/mock_engine/cart_controller.dart';
import '../../core/mock_engine/catalog_controller.dart';
import '../../core/mock_engine/contracts/catalog_repository.dart';
import '../../core/mock_engine/mock_schedule_repository.dart';
import 'widgets/quick_add_sheet.dart';

/// Product Catalogue & Discovery Screen matching Stitch references:
/// - `yog_milk_shop`
/// - `yog_milk_search_empty_state`
class CatalogScreen extends ConsumerStatefulWidget {
  final String? initialCategorySlug;

  const CatalogScreen({super.key, this.initialCategorySlug});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedCategorySlug = 'all';
  String _selectedFatFilter = 'all'; // 'all' | 'low' | 'high'
  String _sortBy =
      'featured'; // 'featured' | 'price_low' | 'price_high' | 'name'
  bool _availableOnly = false;
  String _searchQuery = '';
  final List<String> _recentSearches = [
    'Gir Cow Milk',
    'Bilona Ghee',
    'Malai Paneer',
    'Masala Taak',
  ];

  bool get _hasActiveSheetFilters =>
      _selectedFatFilter != 'all' || _availableOnly || _sortBy != 'featured';

  @override
  void initState() {
    super.initState();
    if (widget.initialCategorySlug != null) {
      _selectedCategorySlug = widget.initialCategorySlug!;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cartState = ref.watch(cartProvider);
    final cartNotifier = ref.read(cartProvider.notifier);
    final catalogState = ref.watch(catalogProvider);
    final scheduleState = ref.watch(scheduleProvider);
    final authState = ref.watch(authControllerProvider);
    final retailer = authState.profile;
    final area = retailer?.area ?? 'Kothrud, Pune';

    // Filter approved Cow & Buffalo milk products by search query, category, fat content, and stock availability
    final approvedProducts = catalogState.retailerProducts;
    final approvedCategories = catalogState.retailerCategories;
    final filteredProducts = approvedProducts.where((p) {
      // 1. Category filter
      if (_selectedCategorySlug != 'all') {
        final category = approvedCategories
            .cast<CategoryEntity?>()
            .firstWhere(
              (c) => c?.slug == _selectedCategorySlug,
              orElse: () => null,
            );
        if (category != null && p.categoryId != category.id) {
          return false;
        }
      }

      // 2. Search query filter
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchesName = p.name.toLowerCase().contains(q);
        final matchesDesc = p.description.toLowerCase().contains(q);
        final matchesCat = p.categoryName.toLowerCase().contains(q);
        final matchesPack = p.packSize.toLowerCase().contains(q);
        if (!matchesName && !matchesDesc && !matchesCat && !matchesPack) {
          return false;
        }
      }

      // 3. Fat content filter
      if (_selectedFatFilter == 'low' && p.fatPercentage > 3.0) {
        return false;
      }
      if (_selectedFatFilter == 'high' && p.fatPercentage <= 4.0) {
        return false;
      }

      // 4. Stock availability filter
      if (_availableOnly && !p.isAvailable) {
        return false;
      }

      return true;
    }).toList();

    // Sort filtered items according to selected sort order
    switch (_sortBy) {
      case 'price_low':
        filteredProducts.sort(
          (a, b) => a.wholesalePrice.compareTo(b.wholesalePrice),
        );
        break;
      case 'price_high':
        filteredProducts.sort(
          (a, b) => b.wholesalePrice.compareTo(a.wholesalePrice),
        );
        break;
      case 'name':
        filteredProducts.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
        break;
      case 'featured':
      default:
        break;
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: YogBottomNavigationBar(
        currentIndex: 1, // Catalog active
        cartItemCount: cartState.itemCount,
        onTap: (index) {
          if (index == 0) {
            context.go('/home');
          } else if (index == 1) {
            // Already here
          } else if (index == 2) {
            context.push('/orders');
          } else if (index == 3) {
            context.push('/invoices');
          } else if (index == 4) {
            context.push('/account');
          }
        },
      ),
      body: YogAmbientBackground(
        child: SafeArea(
          child: Stack(
          children: [
            // Main Scrollable Content
            RefreshIndicator(
              onRefresh: () async {
                await Future.wait([
                  ref.read(catalogProvider.notifier).refresh(),
                  ref.read(scheduleProvider.notifier).refreshSchedule(),
                ]);
              },
              child: CustomScrollView(
                slivers: [
                  // 1. Dawn Batch Status Bar
                  SliverToBoxAdapter(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.base,
                        vertical: AppSpacing.xs,
                      ),
                      color: AppColors.infoLightBlue.withValues(alpha: 0.55),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: AppColors.statusInfo,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    l10n.tr('Morning Batch Ready · Kept Cold at 4°C'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.labelSmall.copyWith(
                                      color: AppColors.onInfoLightBlue,
                                      fontWeight: FontWeight.w600,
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
                              const Icon(
                                Icons.location_on_rounded,
                                size: 14,
                                color: AppColors.onInfoLightBlue,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                area,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelSmall.copyWith(
                                  color: AppColors.onInfoLightBlue,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 2. Navy Header with Brand & Cart Icon
                  SliverToBoxAdapter(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.base,
                        vertical: AppSpacing.md,
                      ),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [AppColors.primary, AppColors.secondary],
                        ),
                        borderRadius: BorderRadius.vertical(
                          bottom: Radius.circular(24),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: ClipOval(
                                    child: Image.asset(
                                      'assets/images/yog_milk_logo.png',
                                      width: 38,
                                      height: 38,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        l10n.tr('Yog Milk'),
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.titleMedium
                                            .copyWith(
                                              fontSize: 21,
                                              color: Colors.white,
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                      Text(
                                        l10n.tr('FROM NATURE TO NOURISH YOU'),
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.labelSmall
                                            .copyWith(
                                              color: AppColors.primaryContainer,
                                              fontSize: 9,
                                              letterSpacing: 0.5,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            children: [
                              IconButton(
                                icon: Icon(
                                  Icons.bolt_rounded,
                                  color: scheduleState.isWindowOpen
                                      ? AppColors.brandOrange
                                      : AppColors.primaryContainer,
                                ),
                                tooltip: scheduleState.isWindowOpen
                                    ? l10n.tr('Quick Add Usual')
                                    : l10n.orderingClosed,
                                onPressed: scheduleState.isWindowOpen
                                    ? () => QuickAddSheet.show(context)
                                    : null,
                              ),
                              Stack(
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.shopping_bag_outlined,
                                      color: Colors.white,
                                    ),
                                    tooltip: l10n.cart,
                                    onPressed: () => context.push('/cart'),
                                  ),
                                  if (cartState.itemCount > 0)
                                    Positioned(
                                      top: 6,
                                      right: 6,
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: const BoxDecoration(
                                          color: AppColors.amberGold,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Text(
                                          '${cartState.itemCount}',
                                          style: const TextStyle(
                                            color: AppColors.textPrimary,
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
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
                    ),
                  ),

                  // 3. Search & Quick Filter Cluster
                  SliverToBoxAdapter(
                    child: Container(
                      color: Colors.white,
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.base,
                        0,
                        AppSpacing.base,
                        AppSpacing.sm,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  height: 46,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: AppRadius.radiusPill,
                                    border: Border.all(
                                      color: AppColors.borderSubtle,
                                    ),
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
                                    onChanged: (val) {
                                      setState(() => _searchQuery = val);
                                    },
                                    decoration: InputDecoration(
                                      hintText: l10n.tr(
                                        'Search milk, ghee, chaas, paneer...',
                                      ),
                                      hintStyle: AppTypography.bodyMedium
                                          .copyWith(color: AppColors.textMuted),
                                      prefixIcon: const Icon(
                                        Icons.search_rounded,
                                        color: AppColors.textMuted,
                                        size: 20,
                                      ),
                                      suffixIcon: _searchQuery.isNotEmpty
                                          ? IconButton(
                                              icon: const Icon(
                                                Icons.clear_rounded,
                                                size: 18,
                                              ),
                                              onPressed: () {
                                                _searchController.clear();
                                                setState(
                                                  () => _searchQuery = '',
                                                );
                                              },
                                            )
                                          : null,
                                      border: InputBorder.none,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            vertical: 12,
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Container(
                                height: 46,
                                width: 46,
                                decoration: BoxDecoration(
                                  color: _hasActiveSheetFilters
                                      ? AppColors.primary
                                      : AppColors.surfaceVedic,
                                  borderRadius: AppRadius.radiusLg,
                                  border: Border.all(
                                    color: _hasActiveSheetFilters
                                        ? AppColors.primary
                                        : AppColors.borderSubtle,
                                  ),
                                ),
                                child: IconButton(
                                  tooltip: l10n.tr('Filter & Sort'),
                                  icon: Icon(
                                    Icons.tune_rounded,
                                    size: 20,
                                    color: _hasActiveSheetFilters
                                        ? AppColors.onPrimary
                                        : AppColors.textPrimary,
                                  ),
                                  onPressed: () =>
                                      _showFilterAndSortSheet(context),
                                ),
                              ),
                            ],
                          ),

                          // Recent Searches Chips (when searching or focused)
                          if (_searchQuery.isEmpty) ...[
                            const SizedBox(height: AppSpacing.xs),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  Text(
                                    '${l10n.tr('Recent')}: ',
                                    style: AppTypography.labelSmall.copyWith(
                                      color: AppColors.textMuted,
                                      fontSize: 10,
                                    ),
                                  ),
                                  ..._recentSearches.map((term) {
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: ActionChip(
                                        label: Text(
                                          term,
                                          style: AppTypography.labelSmall
                                              .copyWith(
                                                color: AppColors.textPrimary,
                                                fontSize: 11,
                                              ),
                                        ),
                                        backgroundColor:
                                            AppColors.surfaceVedic,
                                        side: BorderSide.none,
                                        padding: EdgeInsets.zero,
                                        onPressed: () {
                                          _searchController.text = term;
                                          setState(() => _searchQuery = term);
                                        },
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // 4. Categories Horizontal Selector Pills
                  SliverToBoxAdapter(
                    child: Container(
                      color: Colors.white,
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.base,
                        ),
                        child: Row(
                          children: [
                            _buildCategoryPill(
                              'all',
                              '${l10n.tr('All')} (${approvedProducts.length})',
                            ),
                            ...approvedCategories.map(
                              (c) => _buildCategoryPill(
                                c.slug,
                                l10n.categoryLabel(c.name),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // 5. Dawn Guarantee Ribbon (Boxless)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.base,
                        AppSpacing.sm,
                        AppSpacing.base,
                        AppSpacing.xs,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 2,
                          vertical: AppSpacing.xs,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.wb_twilight_rounded,
                                    size: 16,
                                    color: AppColors.secondary,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      l10n.tr(
                                        'Order by 5:00 PM for 5:30 AM Morning Delivery',
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.labelSmall.copyWith(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.secondary.withValues(
                                  alpha: 0.1,
                                ),
                                borderRadius: AppRadius.radiusPill,
                              ),
                              child: Text(
                                l10n.tr('YogMilk Pure'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelSmall.copyWith(
                                  color: AppColors.secondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  if (!scheduleState.isWindowOpen)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.base,
                          AppSpacing.xs,
                          AppSpacing.base,
                          0,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.statusErrorContainer,
                            borderRadius: AppRadius.radiusMd,
                            border: Border.all(color: AppColors.statusErrorBorder),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.lock_clock_outlined,
                                size: 16,
                                color: AppColors.statusError,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  scheduleState.closureReason != null
                                      ? l10n.tr(scheduleState.closureReason!)
                                      : l10n.trParams(
                                          'Ordering window is closed. Next opening: {time}.',
                                          {
                                            'time': l10n.tr(
                                              scheduleState.nextOpenDisplay,
                                            ),
                                          },
                                        ),
                                  style: AppTypography.labelSmall.copyWith(
                                    color: AppColors.onStatusError,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  // 6. Products List / Grid
                  if (catalogState.isLoading && approvedProducts.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.base,
                          vertical: AppSpacing.lg,
                        ),
                        child: Column(
                          children: [
                            const Center(child: YogMilkDropLoader(size: 48)),
                            const SizedBox(height: AppSpacing.md),
                            ...List.generate(
                              3,
                              (_) => Container(
                                height: 120,
                                margin: const EdgeInsets.only(
                                  bottom: AppSpacing.md,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceContainerLow,
                                  borderRadius: AppRadius.radiusLg,
                                  border: Border.all(
                                    color: AppColors.borderSubtle,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (catalogState.errorMessage != null &&
                      approvedProducts.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xxl),
                        child: YogEmptyState(
                          title: l10n.tr('Unable to Load Catalogue'),
                          message: l10n.tr(catalogState.errorMessage!),
                          icon: Icons.cloud_off_rounded,
                          actionLabel: l10n.retryLabel,
                          onAction: () =>
                              ref.read(catalogProvider.notifier).refresh(),
                        ),
                      ),
                    )
                  else if (filteredProducts.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xxl),
                        child: YogEmptyState(
                          title: l10n.tr('No Dairy Products Found'),
                          message: l10n.trParams(
                            'No items match your filter "{query}". Try resetting the search or category filter.',
                            {'query': _searchQuery},
                          ),
                          icon: Icons.search_off_rounded,
                          actionLabel: l10n.tr('Reset Filters'),
                          onAction: () {
                            setState(() {
                              _searchController.clear();
                              _searchQuery = '';
                              _selectedCategorySlug = 'all';
                              _selectedFatFilter = 'all';
                              _sortBy = 'featured';
                              _availableOnly = false;
                            });
                          },
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.base,
                        AppSpacing.sm,
                        AppSpacing.base,
                        130, // Extra padding ensures last product is completely visible above floating cart bar
                      ),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate((context, index) {
                          final product = filteredProducts[index];
                          final currentQty = cartState.getQuantity(product.id);

                          return Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.md,
                            ),
                            child: YogProductCard(
                              title: product.name,
                              categoryName: product.categoryName,
                              packSize: product.packSize,
                              wholesalePrice: product.wholesalePrice,
                              unitsPerCrate: product.unitsPerCrate,
                              fatPercentage: product.fatPercentage,
                              snfPercentage: product.snfPercentage,
                              imageUrl: product.imageUrl,
                              currentQuantity: currentQty,
                              isAvailable: product.isAvailable,
                              isOrderingOpen: scheduleState.isWindowOpen,
                              onTap: () {
                                context.push('/catalog/${product.id}');
                              },
                              onQuantityChanged: (newQty) {
                                cartNotifier.setQuantity(product, newQty);
                              },
                              onQuickAdd: () {
                                cartNotifier.addCrate(product);
                              },
                            ),
                          );
                        }, childCount: filteredProducts.length),
                      ),
                    ),
                ],
              ),
            ),

            // 7. Sticky Floating Cart Pill Bar (matching Stitch `yog_milk_shop`)
            if (cartState.itemCount > 0)
              Positioned(
                bottom: AppSpacing.base,
                left: AppSpacing.base,
                right: AppSpacing.base,
                child: InkWell(
                  onTap: () => context.push('/cart'),
                  borderRadius: AppRadius.radiusPill,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.base,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: AppRadius.radiusPill,
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x282B2118),
                          blurRadius: 16,
                          offset: Offset(0, 5),
                        ),
                      ],
                      border: Border.all(color: AppColors.primaryBorder),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: const BoxDecoration(
                                  color: AppColors.amberGold,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.water_drop_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            l10n.tr('View Basket'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.titleSmall
                                                .copyWith(
                                                  color: AppColors.onPrimary,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            l10n.trParams(
                                              '• {units} items ({crates} crates)',
                                              {
                                                'units': '${cartState.totalUnits}',
                                                'crates': '${cartState.totalCrates}',
                                              },
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.labelSmall
                                                .copyWith(
                                                  color: AppColors.onPrimary,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      l10n.tr('Morning Delivery · Tomorrow 5:30 AM'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.labelSmall.copyWith(
                                        color: AppColors.onPrimary,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Row(
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '₹${cartState.totalPayable.toStringAsFixed(2)}',
                                style: AppTypography.titleMedium.copyWith(
                                  color: AppColors.onPrimary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              color: AppColors.accentGold,
                              size: 18,
                            ),
                          ],
                        ),
                      ],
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

  Widget _buildCategoryPill(String slug, String label) {
    final isSelected = _selectedCategorySlug == slug;

    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xs),
      child: InkWell(
        onTap: () {
          setState(() => _selectedCategorySlug = slug);
        },
        borderRadius: AppRadius.radiusPill,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary
                : AppColors.surfaceVedic,
            borderRadius: AppRadius.radiusPill,
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.borderSubtle,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.labelSmall.copyWith(
              color: isSelected
                  ? AppColors.onPrimary
                  : AppColors.textSecondary,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  void _showFilterAndSortSheet(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            void updateFilters(VoidCallback fn) {
              setModalState(fn);
              setState(() {});
            }

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.base,
                  AppSpacing.base,
                  AppSpacing.base,
                  AppSpacing.lg,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          l10n.tr('Filter & Sort'),
                          style: AppTypography.titleLarge.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            updateFilters(() {
                              _selectedFatFilter = 'all';
                              _sortBy = 'featured';
                              _availableOnly = false;
                            });
                          },
                          child: Text(l10n.tr('Reset All')),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      l10n.tr('Milk Fat Level'),
                      style: AppTypography.labelMedium.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(l10n.tr('All')),
                          selected: _selectedFatFilter == 'all',
                          onSelected: (_) =>
                              updateFilters(() => _selectedFatFilter = 'all'),
                        ),
                        ChoiceChip(
                          label: Text(l10n.tr('Rich Fat (>4%)')),
                          selected: _selectedFatFilter == 'high',
                          onSelected: (_) =>
                              updateFilters(() => _selectedFatFilter = 'high'),
                        ),
                        ChoiceChip(
                          label: Text(l10n.tr('Light Fat (<=3%)')),
                          selected: _selectedFatFilter == 'low',
                          onSelected: (_) =>
                              updateFilters(() => _selectedFatFilter = 'low'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      l10n.tr('Sort By'),
                      style: AppTypography.labelMedium.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(l10n.tr('Recommended')),
                          selected: _sortBy == 'featured',
                          onSelected: (_) =>
                              updateFilters(() => _sortBy = 'featured'),
                        ),
                        ChoiceChip(
                          label: Text(l10n.tr('Price: Low to High')),
                          selected: _sortBy == 'price_low',
                          onSelected: (_) =>
                              updateFilters(() => _sortBy = 'price_low'),
                        ),
                        ChoiceChip(
                          label: Text(l10n.tr('Price: High to Low')),
                          selected: _sortBy == 'price_high',
                          onSelected: (_) =>
                              updateFilters(() => _sortBy = 'price_high'),
                        ),
                        ChoiceChip(
                          label: Text(l10n.tr('Name A-Z')),
                          selected: _sortBy == 'name',
                          onSelected: (_) =>
                              updateFilters(() => _sortBy = 'name'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        l10n.tr('Show In-Stock Items Only'),
                        style: AppTypography.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      value: _availableOnly,
                      onChanged: (val) =>
                          updateFilters(() => _availableOnly = val),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                        child: Text(l10n.tr('Apply')),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
