export interface ProductCategory {
  id: string;
  name: string; // e.g. "Fresh Milk", "Ghee & Vedic Oils"
  slug: string;
  displayOrder: number;
  itemCount: number;
  isVisible: boolean;
  description?: string;
}

export interface Product {
  id: string;
  sku: string; // e.g. "YM-PRD-001"
  name: string; // e.g. "Gir Cow A2 Milk 1L Pouch"
  description: string;
  categoryId: string;
  categoryName: string;
  imageUrl: string;
  packSize: string; // e.g. "Pack of 20", "1L Bottle", "1kg Block"
  unit: string; // e.g. "1L pouch", "500ml bottle", "1kg block"
  price: number; // Wholesale unit rate in INR (₹)
  wholesalePrice?: number; // Aliased for backwards compatibility
  unitsPerCrate: number;
  minimumQuantity: number; // e.g. 1 pack
  quantityIncrement: number; // e.g. 1 pack
  isAvailable: boolean; // Live availability toggle: ON / OFF
  isActive: boolean; // Active / Inactive harvest status
  fatPercentage?: number; // e.g. 6.0
  snfPercentage?: number; // e.g. 9.0
  stockInCrates?: number;
  batchCode?: string; // e.g. "#FCM-29A"
  storageCondition?: string; // e.g. "Cold storage 3.8°C"
}

export interface CatalogRepository {
  getCategories(): Promise<ProductCategory[]>;
  createCategory(category: Omit<ProductCategory, "id" | "itemCount">): Promise<ProductCategory>;
  updateCategory(id: string, updates: Partial<ProductCategory>): Promise<ProductCategory>;
  deleteCategory(id: string): Promise<boolean>;

  getProducts(filters?: {
    categoryId?: string;
    search?: string;
    availableOnly?: boolean;
    activeOnly?: boolean;
  }): Promise<Product[]>;
  getProductById(id: string): Promise<Product | null>;
  createProduct(product: Omit<Product, "id" | "sku">): Promise<Product>;
  updateProduct(id: string, updates: Partial<Product>): Promise<Product>;
  toggleAvailability(id: string): Promise<Product>;
  toggleActiveStatus(id: string): Promise<Product>;
  deleteProduct(id: string): Promise<boolean>;
}

// ============================================================================
// Live Supabase Catalog Contracts (1:1 with PostgreSQL schema)
// ============================================================================

export interface CategoryRow {
  id: string;
  slug: string;
  name_en: string;
  name_hi: string | null;
  name_mr: string | null;
  description: string | null;
  display_order: number;
  is_visible: boolean;
  created_at: string;
  updated_at: string;
}

export interface ProductRow {
  id: string;
  sku: string;
  category_id: string;
  name_en: string;
  name_hi: string | null;
  name_mr: string | null;
  description_en: string;
  description_hi: string | null;
  description_mr: string | null;
  pack_size: string;
  unit: string;
  units_per_crate: number;
  wholesale_price: string | number;
  minimum_quantity: number;
  quantity_increment: number;
  fat_percentage: string | number | null;
  snf_percentage: string | number | null;
  stock_in_crates: number;
  batch_code: string | null;
  storage_condition: string | null;
  image_url: string | null;
  is_available: boolean;
  is_active: boolean;
  sort_order: number;
  created_at: string;
  updated_at: string;
  categories?: { name_en: string } | Array<{ name_en: string }> | null;
}

export interface CatalogCategoryInput {
  name: string;
  slug?: string;
  description?: string | null;
  displayOrder?: number;
  isVisible?: boolean;
}

export interface CatalogProductInput {
  sku?: string;
  name: string;
  description?: string;
  categoryId: string;
  imageUrl?: string | null;
  packSize: string;
  unit: string;
  price: number;
  unitsPerCrate: number;
  minimumQuantity: number;
  quantityIncrement: number;
  isAvailable: boolean;
  isActive: boolean;
  fatPercentage?: number | null;
  snfPercentage?: number | null;
  stockInCrates?: number;
  batchCode?: string | null;
  storageCondition?: string | null;
  sortOrder?: number;
}

export interface LiveCatalogRepository {
  getCategories(): Promise<ProductCategory[]>;
  createCategory(input: CatalogCategoryInput): Promise<ProductCategory>;
  updateCategory(
    id: string,
    updates: Partial<CatalogCategoryInput>
  ): Promise<ProductCategory>;
  deleteCategory(id: string): Promise<void>;
  getProducts(): Promise<Product[]>;
  createProduct(input: CatalogProductInput): Promise<Product>;
  updateProduct(
    id: string,
    updates: Partial<CatalogProductInput>
  ): Promise<Product>;
  toggleAvailability(id: string, isAvailable: boolean): Promise<Product>;
  toggleActiveStatus(id: string, isActive: boolean): Promise<Product>;
  deleteProduct(id: string): Promise<void>;
  uploadProductImage(file: File): Promise<string>;
}
