import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../catalog/supabase_catalog_repository.dart';
import '../supabase/supabase_config.dart';
import 'auth_controller.dart';
import 'contracts/catalog_repository.dart';
import 'seed/mock_categories.dart';
import 'seed/mock_products.dart';

/// Reactive catalog state combining categories and products so updates,
/// loading skeletons, empty states, and retryable errors propagate cleanly.
class CatalogState {
  final List<CategoryEntity> categories;
  final List<ProductEntity> products;
  final bool isLoading;
  final String? errorMessage;
  final bool isLiveBacked;

  const CatalogState({
    required this.categories,
    required this.products,
    this.isLoading = false,
    this.errorMessage,
    this.isLiveBacked = false,
  });

  List<ProductEntity> get availableProducts =>
      products.where((p) => p.isAvailable).toList();

  /// Approved retailer-facing categories: strictly YogMilk Cow Milk & Buffalo Milk.
  /// Excludes other dairy categories (curd, paneer, ghee, butter) and breed-specific
  /// split categories (A2 / Gir) without mutating backend records.
  List<CategoryEntity> get retailerCategories =>
      categories.where(isApprovedDairyCategory).toList();

  /// Approved retailer-facing milk products belonging to Cow Milk or Buffalo Milk.
  List<ProductEntity> get retailerProducts {
    final approvedIds = retailerCategories.map((c) => c.id).toSet();
    return products
        .where(
          (p) => isApprovedDairyProduct(p, approvedCategoryIds: approvedIds),
        )
        .toList();
  }

  static bool isApprovedDairyCategory(CategoryEntity category) {
    final normalizedName = category.name.trim().toLowerCase();
    final normalizedSlug = category.slug.trim().toLowerCase();
    const blockedTerms = [
      'curd',
      'dahi',
      'taak',
      'buttermilk',
      'paneer',
      'butter',
      'ghee',
      'cheese',
      'lassi',
      'sweet',
      'shrikhand',
      'grocery',
      'a2',
      'gir',
      'sahiwal',
      'murrah',
    ];
    if (blockedTerms.any(
      (t) => normalizedName.contains(t) || normalizedSlug.contains(t),
    )) {
      return false;
    }
    return normalizedName == 'cow milk' ||
        normalizedName == 'buffalo milk' ||
        normalizedSlug == 'cow-milk' ||
        normalizedSlug == 'buffalo-milk' ||
        (normalizedName.contains('cow') && normalizedName.contains('milk')) ||
        (normalizedName.contains('buffalo') && normalizedName.contains('milk'));
  }

  static bool isApprovedDairyProduct(
    ProductEntity product, {
    Set<String>? approvedCategoryIds,
  }) {
    final nameLower = product.name.trim().toLowerCase();
    final catLower = product.categoryName.trim().toLowerCase();
    const nonMilkOrOtherBrandTerms = [
      'paneer',
      'ghee',
      'curd',
      'dahi',
      'taak',
      'buttermilk',
      'butter',
      'cheese',
      'lassi',
      'shrikhand',
      'khoya',
      'mawa',
      'peda',
      'barfi',
      'chaas',
      'amul',
      'mother dairy',
      'gowardhan',
      'chitale',
      'katraj',
      'provilac',
      'humpy',
      'country delight',
      'akshayakalpa',
      'heritage',
      'nandini',
      'verka',
    ];
    if (nonMilkOrOtherBrandTerms.any(
      (t) => nameLower.contains(t) || catLower.contains(t),
    )) {
      return false;
    }
    final inApprovedId =
        approvedCategoryIds != null &&
        approvedCategoryIds.contains(product.categoryId);
    final isCowOrBuffaloCategory =
        catLower == 'cow milk' ||
        catLower == 'buffalo milk' ||
        (catLower.contains('cow') && catLower.contains('milk')) ||
        (catLower.contains('buffalo') && catLower.contains('milk'));
    return (inApprovedId || isCowOrBuffaloCategory) && nameLower.contains('milk');
  }

  ProductEntity? findProduct(String id) {
    try {
      return products.firstWhere((p) => p.id == id);
    } catch (_) {
      return null;
    }
  }

  CatalogState copyWith({
    List<CategoryEntity>? categories,
    List<ProductEntity>? products,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    bool? isLiveBacked,
  }) {
    return CatalogState(
      categories: categories ?? this.categories,
      products: products ?? this.products,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isLiveBacked: isLiveBacked ?? this.isLiveBacked,
    );
  }
}

final catalogRepositoryProvider = Provider<CatalogRepository?>((ref) {
  final client = SupabaseBootstrap.clientOrNull;
  if (client != null) {
    return SupabaseCatalogRepository(client);
  }
  return null;
});

class CatalogNotifier extends StateNotifier<CatalogState> {
  final CatalogRepository? _repo;

  CatalogNotifier(this._repo, {bool shouldLoadImmediately = false})
    : super(
        _repo != null
            ? const CatalogState(
                categories: [],
                products: [],
                isLoading: true,
                isLiveBacked: true,
              )
            : CatalogState(
                categories: List<CategoryEntity>.from(mockCategories),
                products: List<ProductEntity>.from(mockProducts),
                isLoading: false,
                isLiveBacked: false,
              ),
      ) {
    if (_repo != null && shouldLoadImmediately) {
      loadCatalog();
    } else if (_repo != null) {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> loadCatalog() async {
    final repo = _repo;
    if (repo == null) return;

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final results = await Future.wait<dynamic>([
        repo.getCategories(),
        repo.getProducts(),
      ]);
      final categories = results[0] as List<CategoryEntity>;
      final products = results[1] as List<ProductEntity>;

      state = state.copyWith(
        categories: categories,
        products: products,
        isLoading: false,
        clearError: true,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to load product catalogue. Please try again.',
      );
    }
  }

  Future<void> refresh() => loadCatalog();

  Future<ProductEntity?> fetchProductById(String id) async {
    final existing = state.findProduct(id);
    final repo = _repo;
    if (repo == null) return existing;

    try {
      final fetched = await repo.getProductById(id);
      if (fetched != null) {
        upsertProduct(fetched);
      }
      return fetched ?? existing;
    } catch (_) {
      return existing;
    }
  }

  void upsertProduct(ProductEntity product) {
    final index = state.products.indexWhere((p) => p.id == product.id);
    final updated = List<ProductEntity>.from(state.products);
    if (index >= 0) {
      updated[index] = product;
    } else {
      updated.insert(0, product);
    }
    state = state.copyWith(products: updated);
  }

  void setProductAvailability(String productId, bool isAvailable) {
    if (state.isLiveBacked) return;
    final updated = [
      for (final p in state.products)
        if (p.id == productId)
          ProductEntity(
            id: p.id,
            name: p.name,
            categoryId: p.categoryId,
            categoryName: p.categoryName,
            packSize: p.packSize,
            unitsPerCrate: p.unitsPerCrate,
            wholesalePrice: p.wholesalePrice,
            fatPercentage: p.fatPercentage,
            snfPercentage: p.snfPercentage,
            description: p.description,
            isAvailable: isAvailable,
            imageUrl: p.imageUrl,
          )
        else
          p,
    ];
    state = state.copyWith(products: updated);
  }
}

final catalogProvider = StateNotifierProvider<CatalogNotifier, CatalogState>((
  ref,
) {
  final repo = ref.watch(catalogRepositoryProvider);
  final auth = ref.watch(authControllerProvider);
  return CatalogNotifier(repo, shouldLoadImmediately: auth.isAuthenticated);
});
