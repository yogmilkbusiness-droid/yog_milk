import 'package:supabase_flutter/supabase_flutter.dart';
import '../mock_engine/contracts/catalog_repository.dart';

/// Read-only live Supabase repository for retailer product catalogue & categories.
///
/// Strictly enforces active/visible filtering and exposes zero admin mutations.
class SupabaseCatalogRepository implements CatalogRepository {
  SupabaseCatalogRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<CategoryEntity>> getCategories() async {
    final rows = await _client
        .from('categories')
        .select('id, slug, name_en, display_order, is_visible')
        .eq('is_visible', true)
        .order('display_order', ascending: true);

    return (rows as List<dynamic>)
        .map((r) => mapCategoryRow(r as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<ProductEntity>> getProducts({
    String? categoryId,
    String? search,
    int limit = 50,
    int offset = 0,
  }) async {
    var query = _client
        .from('products')
        .select(
          'id, category_id, name_en, description_en, pack_size, unit, '
          'units_per_crate, wholesale_price, fat_percentage, snf_percentage, '
          'image_url, is_available, is_active, sort_order, '
          'categories(name_en, is_visible)',
        )
        .eq('is_active', true);

    if (categoryId != null && categoryId.isNotEmpty) {
      query = query.eq('category_id', categoryId);
    }

    final cleanSearch = search?.trim() ?? '';
    if (cleanSearch.isNotEmpty) {
      final escaped = cleanSearch.replaceAll(',', ' ').replaceAll('%', '');
      query = query.or(
        'name_en.ilike.%$escaped%,description_en.ilike.%$escaped%,pack_size.ilike.%$escaped%',
      );
    }

    final rows = await query
        .order('sort_order', ascending: true)
        .order('name_en', ascending: true)
        .range(offset, offset + limit - 1);

    return (rows as List<dynamic>)
        .map((r) => mapProductRow(r as Map<String, dynamic>))
        .where((p) => p != null)
        .cast<ProductEntity>()
        .toList();
  }

  @override
  Future<ProductEntity?> getProductById(String id) async {
    final row = await _client
        .from('products')
        .select(
          'id, category_id, name_en, description_en, pack_size, unit, '
          'units_per_crate, wholesale_price, fat_percentage, snf_percentage, '
          'image_url, is_available, is_active, sort_order, '
          'categories(name_en, is_visible)',
        )
        .eq('id', id)
        .eq('is_active', true)
        .maybeSingle();

    if (row == null) return null;
    return mapProductRow(row);
  }

  static CategoryEntity mapCategoryRow(Map<String, dynamic> row) {
    return CategoryEntity(
      id: row['id'] as String,
      name: (row['name_en'] as String?) ?? '',
      slug: (row['slug'] as String?) ?? '',
      displayOrder: _parseInt(row['display_order']),
    );
  }

  static ProductEntity? mapProductRow(Map<String, dynamic> row) {
    if (row['is_active'] == false) {
      return null;
    }

    String categoryName = 'Dairy';
    final joinedCat = row['categories'];
    if (joinedCat is Map<String, dynamic>) {
      if (joinedCat['is_visible'] == false) return null;
      categoryName = (joinedCat['name_en'] as String?) ?? 'Dairy';
    } else if (joinedCat is List && joinedCat.isNotEmpty) {
      final first = joinedCat.first;
      if (first is Map<String, dynamic>) {
        if (first['is_visible'] == false) return null;
        categoryName = (first['name_en'] as String?) ?? 'Dairy';
      }
    }

    final rawImage = (row['image_url'] as String?)?.trim();
    final safeImageUrl = (rawImage != null && rawImage.isNotEmpty)
        ? rawImage
        : null;

    final rawPackSize = (row['pack_size'] as String?)?.trim() ?? '';
    final rawUnit = (row['unit'] as String?)?.trim() ?? '';

    return ProductEntity(
      id: row['id'] as String,
      name: (row['name_en'] as String?) ?? '',
      categoryId: (row['category_id'] as String?) ?? '',
      categoryName: categoryName,
      packSize: rawPackSize.isNotEmpty ? rawPackSize : rawUnit,
      unitsPerCrate: _parseInt(row['units_per_crate'], fallback: 1),
      wholesalePrice: _parseDouble(row['wholesale_price']),
      fatPercentage: _parseDouble(row['fat_percentage']),
      snfPercentage: _parseDouble(row['snf_percentage']),
      description: (row['description_en'] as String?) ?? '',
      isAvailable: (row['is_available'] as bool?) ?? false,
      imageUrl: safeImageUrl,
    );
  }

  static int _parseInt(dynamic val, {int fallback = 0}) {
    if (val is int) return val;
    if (val is num) return val.toInt();
    return int.tryParse(val?.toString() ?? '') ?? fallback;
  }

  static double _parseDouble(dynamic val, {double fallback = 0.0}) {
    if (val is double) return val;
    if (val is num) return val.toDouble();
    return double.tryParse(val?.toString() ?? '') ?? fallback;
  }
}
