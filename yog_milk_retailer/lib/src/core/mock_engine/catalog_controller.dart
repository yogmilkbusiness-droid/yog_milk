import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'contracts/catalog_repository.dart';
import 'seed/mock_categories.dart';
import 'seed/mock_products.dart';

/// Reactive catalog state combining categories and products so edits or
/// availability toggles propagate across Home, Shop, Product Detail, and Sheets.
class CatalogState {
  final List<CategoryEntity> categories;
  final List<ProductEntity> products;

  const CatalogState({
    required this.categories,
    required this.products,
  });

  List<ProductEntity> get availableProducts =>
      products.where((p) => p.isAvailable).toList();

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
  }) {
    return CatalogState(
      categories: categories ?? this.categories,
      products: products ?? this.products,
    );
  }
}

class CatalogNotifier extends StateNotifier<CatalogState> {
  CatalogNotifier()
      : super(
          CatalogState(
            categories: List<CategoryEntity>.from(mockCategories),
            products: List<ProductEntity>.from(mockProducts),
          ),
        );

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

final catalogProvider = StateNotifierProvider<CatalogNotifier, CatalogState>((ref) {
  return CatalogNotifier();
});

