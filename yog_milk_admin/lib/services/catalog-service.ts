import { z } from "zod";
import {
  CatalogCategoryInput,
  CatalogProductInput,
  LiveCatalogRepository,
  Product,
  ProductCategory,
} from "@/lib/contracts/product";
import { CatalogError } from "@/lib/repositories/catalog-repository";

const uuidSchema = z.string().uuid("Invalid identifier format.");

export const categoryInputSchema = z.object({
  name: z.string().trim().min(2, "Category name must be at least 2 characters."),
  slug: z.string().trim().optional(),
  description: z.string().trim().nullable().optional(),
  displayOrder: z.number().int().min(0).optional(),
  isVisible: z.boolean().optional(),
});

export const productInputSchema = z.object({
  sku: z.string().trim().min(2).optional(),
  name: z.string().trim().min(2, "Product name must be at least 2 characters."),
  description: z.string().trim().optional(),
  categoryId: uuidSchema,
  imageUrl: z.string().trim().nullable().optional(),
  packSize: z.string().trim().min(1, "Pack size is required."),
  unit: z.string().trim().min(1, "Unit description is required."),
  price: z.number().min(0, "Wholesale price cannot be negative."),
  unitsPerCrate: z
    .number()
    .int()
    .min(1, "Units per crate must be at least 1."),
  minimumQuantity: z
    .number()
    .int()
    .min(1, "Minimum order quantity must be at least 1."),
  quantityIncrement: z
    .number()
    .int()
    .min(1, "Quantity increment must be at least 1."),
  isAvailable: z.boolean(),
  isActive: z.boolean(),
  fatPercentage: z.number().min(0).max(100).nullable().optional(),
  snfPercentage: z.number().min(0).max(100).nullable().optional(),
  stockInCrates: z.number().int().min(0).optional(),
  batchCode: z.string().trim().nullable().optional(),
  storageCondition: z.string().trim().nullable().optional(),
  sortOrder: z.number().int().optional(),
});

export class CatalogService {
  constructor(private readonly repository: LiveCatalogRepository) {}

  async listCategories(): Promise<ProductCategory[]> {
    return this.repository.getCategories();
  }

  async createCategory(input: CatalogCategoryInput): Promise<ProductCategory> {
    const parsed = categoryInputSchema.safeParse(input);
    if (!parsed.success) {
      throw new CatalogError(
        "VALIDATION_ERROR",
        parsed.error.issues[0]?.message ?? "Invalid category input."
      );
    }
    return this.repository.createCategory(parsed.data);
  }

  async updateCategory(
    id: string,
    updates: Partial<CatalogCategoryInput>
  ): Promise<ProductCategory> {
    const idCheck = uuidSchema.safeParse(id);
    if (!idCheck.success) {
      throw new CatalogError("VALIDATION_ERROR", "Invalid category ID.");
    }
    const parsed = categoryInputSchema.partial().safeParse(updates);
    if (!parsed.success) {
      throw new CatalogError(
        "VALIDATION_ERROR",
        parsed.error.issues[0]?.message ?? "Invalid category update."
      );
    }
    return this.repository.updateCategory(idCheck.data, parsed.data);
  }

  async deleteCategory(id: string): Promise<void> {
    const idCheck = uuidSchema.safeParse(id);
    if (!idCheck.success) {
      throw new CatalogError("VALIDATION_ERROR", "Invalid category ID.");
    }
    return this.repository.deleteCategory(idCheck.data);
  }

  async listProducts(): Promise<Product[]> {
    return this.repository.getProducts();
  }

  async createProduct(input: CatalogProductInput): Promise<Product> {
    const parsed = productInputSchema.safeParse(input);
    if (!parsed.success) {
      throw new CatalogError(
        "VALIDATION_ERROR",
        parsed.error.issues[0]?.message ?? "Invalid product input."
      );
    }
    return this.repository.createProduct(parsed.data);
  }

  async updateProduct(
    id: string,
    updates: Partial<CatalogProductInput>
  ): Promise<Product> {
    const idCheck = uuidSchema.safeParse(id);
    if (!idCheck.success) {
      throw new CatalogError("VALIDATION_ERROR", "Invalid product ID.");
    }
    const parsed = productInputSchema.partial().safeParse(updates);
    if (!parsed.success) {
      throw new CatalogError(
        "VALIDATION_ERROR",
        parsed.error.issues[0]?.message ?? "Invalid product update."
      );
    }
    return this.repository.updateProduct(idCheck.data, parsed.data);
  }

  async toggleAvailability(id: string, isAvailable: boolean): Promise<Product> {
    const idCheck = uuidSchema.safeParse(id);
    if (!idCheck.success) {
      throw new CatalogError("VALIDATION_ERROR", "Invalid product ID.");
    }
    return this.repository.toggleAvailability(idCheck.data, isAvailable);
  }

  async toggleActiveStatus(id: string, isActive: boolean): Promise<Product> {
    const idCheck = uuidSchema.safeParse(id);
    if (!idCheck.success) {
      throw new CatalogError("VALIDATION_ERROR", "Invalid product ID.");
    }
    return this.repository.toggleActiveStatus(idCheck.data, isActive);
  }

  async deleteProduct(id: string): Promise<void> {
    const idCheck = uuidSchema.safeParse(id);
    if (!idCheck.success) {
      throw new CatalogError("VALIDATION_ERROR", "Invalid product ID.");
    }
    return this.repository.deleteProduct(idCheck.data);
  }

  async uploadProductImage(file: File): Promise<string> {
    return this.repository.uploadProductImage(file);
  }
}
