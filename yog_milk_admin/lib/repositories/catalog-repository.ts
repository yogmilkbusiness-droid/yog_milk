import { SupabaseClient } from "@supabase/supabase-js";
import {
  CatalogCategoryInput,
  CatalogProductInput,
  CategoryRow,
  LiveCatalogRepository,
  Product,
  ProductCategory,
  ProductRow,
} from "@/lib/contracts/product";

export type CatalogErrorCode =
  | "UNAUTHENTICATED"
  | "FORBIDDEN"
  | "NOT_FOUND"
  | "VALIDATION_ERROR"
  | "CONFLICT"
  | "NETWORK_ERROR"
  | "DATABASE_ERROR";

export class CatalogError extends Error {
  public readonly code: CatalogErrorCode;

  constructor(code: CatalogErrorCode, message: string) {
    super(message);
    this.name = "CatalogError";
    this.code = code;
  }
}

const ALLOWED_IMAGE_TYPES = new Set([
  "image/jpeg",
  "image/png",
  "image/webp",
]);
const MAX_IMAGE_BYTES = 5 * 1024 * 1024;

function slugify(value: string): string {
  const clean = value
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "");
  return clean || `category-${Date.now()}`;
}

function extractCategoryName(
  joined: ProductRow["categories"]
): string {
  if (!joined) return "Uncategorized";
  if (Array.isArray(joined)) return joined[0]?.name_en ?? "Uncategorized";
  return joined.name_en ?? "Uncategorized";
}

function mapCategoryRow(row: CategoryRow, itemCount = 0): ProductCategory {
  return {
    id: row.id,
    name: row.name_en,
    slug: row.slug,
    displayOrder: row.display_order,
    itemCount,
    isVisible: row.is_visible,
    description: row.description ?? undefined,
  };
}

function mapProductRow(row: ProductRow): Product {
  const price = Number(row.wholesale_price) || 0;
  return {
    id: row.id,
    sku: row.sku,
    name: row.name_en,
    description: row.description_en ?? "",
    categoryId: row.category_id,
    categoryName: extractCategoryName(row.categories),
    imageUrl: row.image_url ?? "",
    packSize: row.pack_size,
    unit: row.unit,
    price,
    wholesalePrice: price,
    unitsPerCrate: row.units_per_crate,
    minimumQuantity: row.minimum_quantity,
    quantityIncrement: row.quantity_increment,
    isAvailable: row.is_available,
    isActive: row.is_active,
    fatPercentage:
      row.fat_percentage !== null && row.fat_percentage !== undefined
        ? Number(row.fat_percentage)
        : undefined,
    snfPercentage:
      row.snf_percentage !== null && row.snf_percentage !== undefined
        ? Number(row.snf_percentage)
        : undefined,
    stockInCrates: row.stock_in_crates,
    batchCode: row.batch_code ?? undefined,
    storageCondition: row.storage_condition ?? undefined,
  };
}

function classifyError(error: {
  code?: string;
  message?: string;
  status?: number;
}): CatalogError {
  const msg = error.message ?? "Unexpected catalog database error.";
  if (
    error.status === 401 ||
    /jwt|session|not authenticated|auth\.uid/i.test(msg)
  ) {
    return new CatalogError(
      "UNAUTHENTICATED",
      "Your administrator session has expired or is not signed in."
    );
  }
  if (
    error.code === "42501" ||
    error.status === 403 ||
    /row-level security|permission denied|insufficient_privilege|unauthorized/i.test(
      msg
    )
  ) {
    return new CatalogError(
      "FORBIDDEN",
      "Access denied: Only SUPER_ADMIN or WAREHOUSE_SUPERVISOR can modify catalog items."
    );
  }
  if (error.code === "23505") {
    return new CatalogError(
      "CONFLICT",
      "A category or product with this SKU or slug already exists."
    );
  }
  if (error.code === "23503") {
    return new CatalogError(
      "CONFLICT",
      "Cannot delete this record because it is referenced by existing products, orders, or invoices. Deactivate or hide it instead."
    );
  }
  if (error.code === "23514" || error.code === "22023") {
    return new CatalogError("VALIDATION_ERROR", msg);
  }
  if (error.code === "P0002" || /not found/i.test(msg)) {
    return new CatalogError("NOT_FOUND", msg);
  }
  if (/fetch|network|failed to fetch|timeout/i.test(msg)) {
    return new CatalogError(
      "NETWORK_ERROR",
      "Network error while communicating with Supabase. Please retry."
    );
  }
  return new CatalogError("DATABASE_ERROR", msg);
}

export class SupabaseCatalogRepository implements LiveCatalogRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  private async ensureAuthenticated(): Promise<void> {
    const { data, error } = await this.supabase.auth.getUser();
    if (error || !data.user) {
      throw new CatalogError(
        "UNAUTHENTICATED",
        "Sign in with an active administrator account to access catalog data."
      );
    }
  }

  private async generateNextSku(): Promise<string> {
    const { data, error } = await this.supabase
      .from("products")
      .select("sku")
      .like("sku", "YM-PRD-%");

    if (error) throw classifyError(error);

    let maxNum = 0;
    for (const row of data ?? []) {
      const match = String(row.sku).match(/^YM-PRD-(\d+)$/i);
      if (match) {
        const n = parseInt(match[1], 10);
        if (n > maxNum) maxNum = n;
      }
    }
    return `YM-PRD-${String(maxNum + 1).padStart(3, "0")}`;
  }

  async getCategories(): Promise<ProductCategory[]> {
    try {
      await this.ensureAuthenticated();

      const [catsRes, countsRes] = await Promise.all([
        this.supabase
          .from("categories")
          .select("*")
          .order("display_order", { ascending: true })
          .order("name_en", { ascending: true })
          .returns<CategoryRow[]>(),
        this.supabase.from("products").select("category_id"),
      ]);

      if (catsRes.error) throw classifyError(catsRes.error);
      if (countsRes.error) throw classifyError(countsRes.error);

      const countMap = new Map<string, number>();
      for (const row of countsRes.data ?? []) {
        const cid = String(row.category_id);
        countMap.set(cid, (countMap.get(cid) ?? 0) + 1);
      }

      return (catsRes.data ?? []).map((row) =>
        mapCategoryRow(row, countMap.get(row.id) ?? 0)
      );
    } catch (err) {
      if (err instanceof CatalogError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async createCategory(input: CatalogCategoryInput): Promise<ProductCategory> {
    try {
      await this.ensureAuthenticated();

      const { data, error } = await this.supabase
        .from("categories")
        .insert({
          name_en: input.name.trim(),
          slug: input.slug?.trim() || slugify(input.name),
          description: input.description?.trim() || null,
          display_order: input.displayOrder ?? 0,
          is_visible: input.isVisible ?? true,
        })
        .select("*")
        .single<CategoryRow>();

      if (error) throw classifyError(error);
      return mapCategoryRow(data, 0);
    } catch (err) {
      if (err instanceof CatalogError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async updateCategory(
    id: string,
    updates: Partial<CatalogCategoryInput>
  ): Promise<ProductCategory> {
    try {
      await this.ensureAuthenticated();

      const payload: Record<string, unknown> = {};
      if (updates.name !== undefined) payload.name_en = updates.name.trim();
      if (updates.slug !== undefined) payload.slug = slugify(updates.slug);
      if (updates.description !== undefined)
        payload.description = updates.description?.trim() || null;
      if (updates.displayOrder !== undefined)
        payload.display_order = updates.displayOrder;
      if (updates.isVisible !== undefined)
        payload.is_visible = updates.isVisible;

      const { data, error } = await this.supabase
        .from("categories")
        .update(payload)
        .eq("id", id)
        .select("*")
        .maybeSingle<CategoryRow>();

      if (error) throw classifyError(error);
      if (!data) {
        throw new CatalogError(
          "NOT_FOUND",
          "Category not found or permission denied."
        );
      }

      const { count } = await this.supabase
        .from("products")
        .select("id", { count: "exact", head: true })
        .eq("category_id", id);

      return mapCategoryRow(data, count ?? 0);
    } catch (err) {
      if (err instanceof CatalogError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async deleteCategory(id: string): Promise<void> {
    try {
      await this.ensureAuthenticated();

      const { error } = await this.supabase
        .from("categories")
        .delete()
        .eq("id", id);

      if (error) throw classifyError(error);
    } catch (err) {
      if (err instanceof CatalogError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async getProducts(): Promise<Product[]> {
    try {
      await this.ensureAuthenticated();

      const { data, error } = await this.supabase
        .from("products")
        .select("*, categories(name_en)")
        .order("sort_order", { ascending: true })
        .order("sku", { ascending: true })
        .returns<ProductRow[]>();

      if (error) throw classifyError(error);
      return (data ?? []).map(mapProductRow);
    } catch (err) {
      if (err instanceof CatalogError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async createProduct(input: CatalogProductInput): Promise<Product> {
    try {
      await this.ensureAuthenticated();

      const sku = input.sku?.trim().toUpperCase() || (await this.generateNextSku());

      const { data, error } = await this.supabase
        .from("products")
        .insert({
          sku,
          category_id: input.categoryId,
          name_en: input.name.trim(),
          description_en: input.description?.trim() ?? "",
          pack_size: input.packSize.trim(),
          unit: input.unit.trim(),
          units_per_crate: input.unitsPerCrate,
          wholesale_price: Number(input.price.toFixed(2)),
          minimum_quantity: input.minimumQuantity,
          quantity_increment: input.quantityIncrement,
          fat_percentage: input.fatPercentage ?? null,
          snf_percentage: input.snfPercentage ?? null,
          stock_in_crates: input.stockInCrates ?? 0,
          batch_code: input.batchCode?.trim() || null,
          storage_condition: input.storageCondition?.trim() || null,
          image_url: input.imageUrl?.trim() || null,
          is_available: input.isAvailable,
          is_active: input.isActive,
          sort_order: input.sortOrder ?? 0,
        })
        .select("*, categories(name_en)")
        .single<ProductRow>();

      if (error) throw classifyError(error);
      return mapProductRow(data);
    } catch (err) {
      if (err instanceof CatalogError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async updateProduct(
    id: string,
    updates: Partial<CatalogProductInput>
  ): Promise<Product> {
    try {
      await this.ensureAuthenticated();

      const payload: Record<string, unknown> = {};
      if (updates.name !== undefined) payload.name_en = updates.name.trim();
      if (updates.description !== undefined)
        payload.description_en = updates.description.trim();
      if (updates.categoryId !== undefined)
        payload.category_id = updates.categoryId;
      if (updates.imageUrl !== undefined)
        payload.image_url = updates.imageUrl?.trim() || null;
      if (updates.packSize !== undefined)
        payload.pack_size = updates.packSize.trim();
      if (updates.unit !== undefined) payload.unit = updates.unit.trim();
      if (updates.price !== undefined)
        payload.wholesale_price = Number(updates.price.toFixed(2));
      if (updates.unitsPerCrate !== undefined)
        payload.units_per_crate = updates.unitsPerCrate;
      if (updates.minimumQuantity !== undefined)
        payload.minimum_quantity = updates.minimumQuantity;
      if (updates.quantityIncrement !== undefined)
        payload.quantity_increment = updates.quantityIncrement;
      if (updates.isAvailable !== undefined)
        payload.is_available = updates.isAvailable;
      if (updates.isActive !== undefined) payload.is_active = updates.isActive;
      if (updates.fatPercentage !== undefined)
        payload.fat_percentage = updates.fatPercentage;
      if (updates.snfPercentage !== undefined)
        payload.snf_percentage = updates.snfPercentage;
      if (updates.stockInCrates !== undefined)
        payload.stock_in_crates = updates.stockInCrates;
      if (updates.batchCode !== undefined)
        payload.batch_code = updates.batchCode?.trim() || null;
      if (updates.storageCondition !== undefined)
        payload.storage_condition = updates.storageCondition?.trim() || null;
      if (updates.sortOrder !== undefined)
        payload.sort_order = updates.sortOrder;

      const { data, error } = await this.supabase
        .from("products")
        .update(payload)
        .eq("id", id)
        .select("*, categories(name_en)")
        .maybeSingle<ProductRow>();

      if (error) throw classifyError(error);
      if (!data) {
        throw new CatalogError(
          "NOT_FOUND",
          "Product not found or permission denied."
        );
      }
      return mapProductRow(data);
    } catch (err) {
      if (err instanceof CatalogError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async toggleAvailability(id: string, isAvailable: boolean): Promise<Product> {
    return this.updateProduct(id, { isAvailable });
  }

  async toggleActiveStatus(id: string, isActive: boolean): Promise<Product> {
    return this.updateProduct(id, { isActive });
  }

  async deleteProduct(id: string): Promise<void> {
    try {
      await this.ensureAuthenticated();

      const { error } = await this.supabase
        .from("products")
        .delete()
        .eq("id", id);

      if (error) throw classifyError(error);
    } catch (err) {
      if (err instanceof CatalogError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async uploadProductImage(file: File): Promise<string> {
    try {
      await this.ensureAuthenticated();

      if (!ALLOWED_IMAGE_TYPES.has(file.type)) {
        throw new CatalogError(
          "VALIDATION_ERROR",
          "Only JPEG, PNG, and WebP images are supported."
        );
      }
      if (file.size > MAX_IMAGE_BYTES) {
        throw new CatalogError(
          "VALIDATION_ERROR",
          "Product image must be 5 MB or smaller."
        );
      }

      const ext =
        file.type === "image/png"
          ? "png"
          : file.type === "image/webp"
          ? "webp"
          : "jpg";
      const baseName = file.name
        .replace(/\.[^.]+$/, "")
        .toLowerCase()
        .replace(/[^a-z0-9-]+/g, "-")
        .replace(/^-+|-+$/g, "")
        .slice(0, 40) || "product";

      const path = `products/${Date.now()}-${baseName}.${ext}`;

      const { error: uploadError } = await this.supabase.storage
        .from("product-images")
        .upload(path, file, {
          upsert: false,
          contentType: file.type,
        });

      if (uploadError) throw classifyError(uploadError);

      const { data } = this.supabase.storage
        .from("product-images")
        .getPublicUrl(path);

      if (!data?.publicUrl) {
        throw new CatalogError(
          "DATABASE_ERROR",
          "Image uploaded, but public URL could not be resolved."
        );
      }

      return data.publicUrl;
    } catch (err) {
      if (err instanceof CatalogError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }
}
