import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/design_system/tokens/app_colors.dart';
import '../../core/design_system/tokens/app_radius.dart';
import '../../core/design_system/tokens/app_spacing.dart';
import '../../core/design_system/tokens/app_typography.dart';
import '../../core/design_system/widgets/yog_button.dart';
import '../../core/design_system/widgets/yog_dairy_artwork.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/mock_engine/cart_controller.dart';
import '../../core/mock_engine/catalog_controller.dart';
import '../../core/mock_engine/contracts/catalog_repository.dart';
import '../../core/mock_engine/mock_schedule_repository.dart';

/// Product Detail Screen matching Stitch reference:
/// `yog_milk_product_detail`
class ProductDetailScreen extends ConsumerStatefulWidget {
  final String productId;

  const ProductDetailScreen({super.key, required this.productId});

  @override
  ConsumerState<ProductDetailScreen> createState() =>
      _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  int _selectedCrates = 1;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final catalogState = ref.watch(catalogProvider);
    final scheduleState = ref.watch(scheduleProvider);
    final catalogProducts = catalogState.products;
    final product = catalogProducts.cast<ProductEntity?>().firstWhere(
      (p) => p?.id == widget.productId,
      orElse: () => null,
    );

    if (product == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0.5,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: AppColors.textPrimary,
            ),
            onPressed: () => context.pop(),
          ),
          title: Text(l10n.tr('Product Details')),
        ),
        body: Center(
          child: catalogState.isLoading
              ? const YogMilkDropLoader(size: 52)
              : Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.inventory_2_outlined,
                        size: 48,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        catalogState.errorMessage != null
                            ? l10n.tr(catalogState.errorMessage!)
                            : l10n.tr('This product is currently unavailable.'),
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      YogButton(
                        label: l10n.retryLabel,
                        isFullWidth: false,
                        onPressed: () => ref
                            .read(catalogProvider.notifier)
                            .fetchProductById(widget.productId),
                      ),
                    ],
                  ),
                ),
        ),
      );
    }

    final cartState = ref.watch(cartProvider);
    final cartNotifier = ref.read(cartProvider.notifier);
    final existingQty = cartState.getQuantity(product.id);

    final crateUnits = product.unitsPerCrate;
    final singleCratePrice = product.wholesalePrice * crateUnits;
    final totalUnitsToAdd = _selectedCrates * crateUnits;
    final totalCratesCost = _selectedCrates * singleCratePrice;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text(
          product.name,
          style: AppTypography.titleMedium.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.share_outlined,
              color: AppColors.textSecondary,
            ),
            tooltip: l10n.tr('Share Product'),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    l10n.trParams(
                      'Sharing wholesale link for {name}',
                      {'name': product.name},
                    ),
                  ),
                  duration: const Duration(seconds: 1),
                ),
              );
            },
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(
                  Icons.shopping_bag_outlined,
                  color: AppColors.textPrimary,
                ),
                tooltip: l10n.tr('Shopping Cart'),
                onPressed: () => context.push('/cart'),
              ),
              if (cartState.itemCount > 0)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    child: Text(
                      '${cartState.itemCount}',
                      style: const TextStyle(
                        color: AppColors.onPrimary,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      bottomNavigationBar: _buildStickyBottomBar(
        context,
        l10n,
        product,
        cartNotifier,
        totalUnitsToAdd,
        totalCratesCost,
        existingQty,
        scheduleState.isWindowOpen,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
        children: [
          const SizedBox(height: AppSpacing.sm),

          // 1. Hero Showcase Container (Warm Cream Accent)
          _buildHeroShowcase(l10n, product),
          const SizedBox(height: AppSpacing.md),

          // 2. Editorial Title & Wholesale Price Structure
          _buildPriceStructure(l10n, product, singleCratePrice),
          const SizedBox(height: AppSpacing.md),

          // 3. Purity Standards Ribbon (Horizontal Scroll)
          _buildPurityStandardsRibbon(l10n),
          const SizedBox(height: AppSpacing.md),

          // 4. Vedic Heritage & Provenance Narrative Box
          _buildHeritageBox(l10n, product),
          const SizedBox(height: AppSpacing.md),

          // 5. Commercial B2B Product Specifications Table
          _buildSpecificationsTable(l10n, product),
          const SizedBox(height: AppSpacing.md),

          // 6. Purity & Lab Guarantee Card
          _buildLabGuaranteeCard(l10n),
          const SizedBox(height: AppSpacing.xxl),
        ],
      ),
    );
  }

  Widget _buildHeroShowcase(AppLocalizations l10n, ProductEntity product) {
    return Container(
      width: double.infinity,
      height: 240,
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Stack(
        children: [
          // Decorative Watermark
          Positioned(
            right: -20,
            bottom: -20,
            child: Icon(
              Icons.spa_rounded,
              size: 140,
              color: AppColors.secondary.withValues(alpha: 0.08),
            ),
          ),
          // Floating Badges Row
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 6,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.95),
                    borderRadius: AppRadius.radiusPill,
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.workspace_premium_rounded,
                        color: AppColors.secondary,
                        size: 16,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          l10n.tr('100% Desi Dairy Sanctuary'),
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelSmall.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    shape: BoxShape.circle,
                  ),
                  child: ClipOval(
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Image.asset(
                        'assets/images/yog_milk_logo_transparent.png',
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.water_drop_rounded,
                          color: AppColors.secondary,
                          size: 16,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Product Silhouette / Image Centerpiece
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (product.imageUrl != null &&
                    product.imageUrl!.trim().isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: CachedNetworkImage(
                      imageUrl: product.imageUrl!.trim(),
                      width: 112,
                      height: 112,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => _buildHeroFallbackIcon(product),
                      errorWidget: (_, _, _) => _buildHeroFallbackIcon(product),
                    ),
                  )
                else
                  _buildHeroFallbackIcon(product),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: AppRadius.radiusPill,
                  ),
                  child: Text(
                    product.packSize,
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.onPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Carousel Dots Overlay
          Positioned(
            bottom: AppSpacing.sm,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 20,
                  height: 6,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: AppRadius.radiusPill,
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.25),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.25),
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceStructure(
    AppLocalizations l10n,
    ProductEntity product,
    double cratePrice,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: AppColors.infoLightBlue,
                borderRadius: AppRadius.radiusPill,
                border: Border.all(color: AppColors.infoLightBlueBorder),
              ),
              child: Text(
                l10n.tr('Dawn Chilled · 4°C'),
                style: AppTypography.labelSmall.copyWith(
                  color: AppColors.onInfoLightBlue,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                '• ${l10n.tr('Whole Fresh')} ${l10n.categoryLabel(product.categoryName)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelSmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          product.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.headlineSmall.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          product.description,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // Price Breakdown Container
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: AppRadius.radiusLg,
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          flex: 2,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '₹${product.wholesalePrice.toStringAsFixed(2)}',
                              style: AppTypography.headlineMedium.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            l10n.tr('/ unit'),
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.trParams(
                        '₹{price} per Crate of {units} units',
                        {
                          'price': cratePrice.toStringAsFixed(2),
                          'units': '${product.unitsPerCrate}',
                        },
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.secondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerHigh,
                  borderRadius: AppRadius.radiusPill,
                ),
                child: Text(
                  l10n.tr('Bulk Dawn Drop'),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPurityStandardsRibbon(AppLocalizations l10n) {
    final standards = [
      (l10n.tr('Zero Hormones'), Icons.verified_rounded),
      (l10n.tr('Sanitized Packaging'), Icons.sanitizer_rounded),
      (l10n.tr('Tested for 26 Adulterants'), Icons.science_rounded),
      (l10n.tr('Purity Checked'), Icons.workspace_premium_rounded),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                l10n.tr('Quality Standards'),
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleSmall.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              l10n.tr('Purity Checked'),
              style: AppTypography.labelSmall.copyWith(
                color: AppColors.secondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: standards.map((item) {
              return Container(
                margin: const EdgeInsets.only(right: AppSpacing.sm),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: AppRadius.radiusPill,
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Row(
                  children: [
                    Icon(item.$2, size: 16, color: AppColors.secondary),
                    const SizedBox(width: 6),
                    Text(
                      item.$1,
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildHeritageBox(AppLocalizations l10n, ProductEntity product) {
    return Container(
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
              const Icon(Icons.spa_rounded, color: AppColors.secondary, size: 20),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  l10n.tr('Farm Origin & Quality'),
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleMedium.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.tr(
              'Fresh milk from local farms in Satara and Nashik. Chilled to 4°C within 45 minutes of morning milking and packed with zero preservatives.',
            ),
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpecificationsTable(
    AppLocalizations l10n,
    ProductEntity product,
  ) {
    final rows = [
      (l10n.tr('Pack Size'), product.packSize),
      (
        l10n.tr('Wholesale Crate'),
        l10n.trParams(
          '1 Crate = {units} units',
          {'units': '${product.unitsPerCrate}'},
        ),
      ),
      (
        l10n.tr('Fat Content'),
        l10n.trParams(
          '{pct}% Standardized',
          {'pct': product.fatPercentage.toStringAsFixed(1)},
        ),
      ),
      (
        l10n.tr('SNF Content'),
        l10n.trParams(
          '{pct}% Solids-not-fat',
          {'pct': product.snfPercentage.toStringAsFixed(1)},
        ),
      ),
      (
        l10n.tr('Minimum Order'),
        l10n.trParams(
          'Min 1 crate ({units} pkts)',
          {'units': '${product.unitsPerCrate}'},
        ),
      ),
      (
        l10n.tr('Storage Temperature'),
        l10n.tr('Chilled 2°C - 4°C (Do not freeze)'),
      ),
      (l10n.tr('Shelf Life'), l10n.tr('48 Hours from Dawn Dispatch')),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusXl,
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.tr('Product Specifications'),
                  style: AppTypography.titleSmall.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  l10n.tr('Batch Transparency'),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: rows.length,
            separatorBuilder: (context, index) =>
                const Divider(height: 1, indent: 16, endIndent: 16),
            itemBuilder: (context, index) {
              final row = rows[index];
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.base,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      flex: 4,
                      child: Text(
                        row.$1,
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      flex: 5,
                      child: Text(
                        row.$2,
                        textAlign: TextAlign.end,
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLabGuaranteeCard(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerHigh,
        borderRadius: AppRadius.radiusXl,
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: AppRadius.radiusMd,
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: const Icon(
              Icons.task_alt_rounded,
              color: AppColors.secondary,
              size: 24,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      l10n.tr('Purity & Lab Guarantee'),
                      style: AppTypography.titleSmall.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: AppRadius.radiusPill,
                      ),
                      child: Text(
                        l10n.tr('Verified'),
                        style: AppTypography.labelSmall.copyWith(
                          color: AppColors.secondary,
                          fontWeight: FontWeight.w800,
                          fontSize: 9,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.tr(
                    'Every dawn batch is tested by an accredited independent laboratory for A2 beta-casein purity, somatic cell count, and antibiotics.',
                  ),
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.tr('Certificate Stamp: Tested 31 Oct 2026'),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroFallbackIcon(ProductEntity product) {
    final source = '${product.categoryName} ${product.name}'.toLowerCase();
    final variant = source.contains('buffalo')
        ? YogDairyIllustrationVariant.buffaloMilk
        : source.contains('cow')
        ? YogDairyIllustrationVariant.cowMilk
        : YogDairyIllustrationVariant.milkBottle;
    return Container(
      width: 96,
      height: 96,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: YogDairyIllustration(variant: variant, size: 72),
    );
  }

  Widget _buildStickyBottomBar(
    BuildContext context,
    AppLocalizations l10n,
    ProductEntity product,
    CartNotifier cartNotifier,
    int totalUnitsToAdd,
    double totalCratesCost,
    int existingQty,
    bool isOrderingOpen,
  ) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.borderSubtle)),
        boxShadow: [
          BoxShadow(
            color: Color(0x0E2B2118),
            blurRadius: 14,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                // Crate stepper
                Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 48,
                        ),
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.remove, size: 18),
                        onPressed: _selectedCrates > 1
                            ? () {
                                setState(() => _selectedCrates--);
                              }
                            : null,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '$_selectedCrates',
                              style: AppTypography.titleMedium.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              l10n.crates,
                              style: AppTypography.labelSmall.copyWith(
                                color: AppColors.textSecondary,
                                fontSize: 9,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 48,
                        ),
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.add, size: 18),
                        onPressed: () {
                          setState(() => _selectedCrates++);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),

                // Add to Cart CTA
                Expanded(
                  child: YogButton(
                    label: !isOrderingOpen
                        ? l10n.orderingClosed
                        : !product.isAvailable
                        ? l10n.tr('Currently Out of Stock')
                        : existingQty > 0
                        ? l10n.trParams(
                            'Update Basket · ₹{price}',
                            {'price': totalCratesCost.toStringAsFixed(2)},
                          )
                        : l10n.trParams(
                            'Add to Basket · ₹{price}',
                            {'price': totalCratesCost.toStringAsFixed(2)},
                          ),
                    icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                    height: 48,
                    onPressed: (!product.isAvailable || !isOrderingOpen)
                        ? null
                        : () {
                            cartNotifier.setQuantity(product, totalUnitsToAdd);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  l10n.trParams(
                                    'Added {crates} crates ({units} units) to basket!',
                                    {
                                      'crates': '$_selectedCrates',
                                      'units': '$totalUnitsToAdd',
                                    },
                                  ),
                                ),
                                backgroundColor: AppColors.textPrimary,
                                action: SnackBarAction(
                                  label: l10n.tr('View Cart'),
                                  textColor: AppColors.secondaryLight,
                                  onPressed: () {
                                    context.push('/cart');
                                  },
                                ),
                              ),
                            );
                          },
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: AppColors.statusSuccess,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Next dispatch: Tomorrow Dawn 5:30 AM drop',
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
