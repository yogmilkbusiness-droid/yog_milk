"use client";

import { useState, useMemo, useEffect, useCallback } from "react";
import {
  Package,
  PlusCircle,
  FolderTree,
  Search,
  CheckCircle2,
  XCircle,
  Eye,
  EyeOff,
  Edit2,
  Trash2,
  Copy,
  ChevronLeft,
  ChevronRight,
  ArrowUpDown,
  Layers,
  ThermometerSnowflake,
  ShieldCheck,
  Download,
  AlertCircle,
  RefreshCw,
} from "lucide-react";
import {
  CatalogProductInput,
  Product,
  ProductCategory,
} from "@/lib/contracts/product";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import { SupabaseCatalogRepository } from "@/lib/repositories/catalog-repository";
import { CatalogService } from "@/lib/services/catalog-service";
import { ProductDrawerModal } from "@/components/features/catalog/ProductDrawerModal";
import { CategoryModal } from "@/components/features/catalog/CategoryModal";
import { ProductDetailModal } from "@/components/features/catalog/ProductDetailModal";
import { useAdminAuth } from "@/components/auth/AuthContext";
import { downloadCsvFile } from "@/lib/mock/store-sync";
import { cn } from "@/lib/utils";

export default function CatalogPage() {
  const { permissions } = useAdminAuth();
  const canManage = Boolean(permissions?.canManageCatalog);

  const catalogService = useMemo(
    () =>
      new CatalogService(
        new SupabaseCatalogRepository(createSupabaseBrowserClient())
      ),
    []
  );

  const [products, setProducts] = useState<Product[]>([]);
  const [categories, setCategories] = useState<ProductCategory[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [isRefreshing, setIsRefreshing] = useState(false);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [mutatingId, setMutatingId] = useState<string | null>(null);

  // Filters & Search
  const [searchQuery, setSearchQuery] = useState("");
  const [selectedCategory, setSelectedCategory] = useState<string>("all");
  const [availabilityFilter, setAvailabilityFilter] = useState<string>("all");
  const [sortBy, setSortBy] = useState<string>("priority");

  // Pagination
  const [currentPage, setCurrentPage] = useState(1);
  const pageSize = 8;

  // Modal states
  const [isDrawerOpen, setIsDrawerOpen] = useState(false);
  const [editingProduct, setEditingProduct] = useState<Product | null>(null);
  const [selectedProductForDetail, setSelectedProductForDetail] =
    useState<Product | null>(null);
  const [isCategoryModalOpen, setIsCategoryModalOpen] = useState(false);

  // Toast message
  const [toastMessage, setToastMessage] = useState<string | null>(null);
  const [toastIsError, setToastIsError] = useState(false);

  const showToast = useCallback((msg: string, isError = false) => {
    setToastMessage(msg);
    setToastIsError(isError);
    setTimeout(() => {
      setToastMessage(null);
    }, 3500);
  }, []);

  const loadCatalog = useCallback(
    async (background = false) => {
      if (background) {
        setIsRefreshing(true);
      } else {
        setIsLoading(true);
      }
      setLoadError(null);
      try {
        const [liveCategories, liveProducts] = await Promise.all([
          catalogService.listCategories(),
          catalogService.listProducts(),
        ]);
        setCategories(liveCategories);
        setProducts(liveProducts);
      } catch (err) {
        setLoadError(
          err instanceof Error
            ? err.message
            : "Failed to load catalog from Supabase."
        );
      } finally {
        setIsLoading(false);
        setIsRefreshing(false);
      }
    },
    [catalogService]
  );

  useEffect(() => {
    void loadCatalog(false);
  }, [loadCatalog]);

  // Calculations & Counts
  const totalSkuCount = products.length;
  const availableCount = products.filter((p) => p.isAvailable).length;
  const unavailableCount = totalSkuCount - availableCount;
  const activeCount = products.filter((p) => p.isActive).length;

  // Category counts
  const categoryCounts = useMemo(() => {
    const counts: Record<string, number> = { all: products.length };
    products.forEach((p) => {
      counts[p.categoryId] = (counts[p.categoryId] || 0) + 1;
    });
    return counts;
  }, [products]);

  // Filtered & Sorted Products
  const filteredProducts = useMemo(() => {
    return products
      .filter((p) => {
        if (searchQuery.trim()) {
          const q = searchQuery.toLowerCase().trim();
          const matchName = p.name.toLowerCase().includes(q);
          const matchSku = p.sku.toLowerCase().includes(q);
          const matchCat = p.categoryName.toLowerCase().includes(q);
          const matchUnit = p.unit.toLowerCase().includes(q);
          const matchBatch = p.batchCode
            ? p.batchCode.toLowerCase().includes(q)
            : false;
          if (
            !matchName &&
            !matchSku &&
            !matchCat &&
            !matchUnit &&
            !matchBatch
          ) {
            return false;
          }
        }

        if (selectedCategory !== "all" && p.categoryId !== selectedCategory) {
          return false;
        }

        if (availabilityFilter === "available" && !p.isAvailable) {
          return false;
        }
        if (availabilityFilter === "unavailable" && p.isAvailable) {
          return false;
        }

        return true;
      })
      .sort((a, b) => {
        if (sortBy === "name_asc") {
          return a.name.localeCompare(b.name);
        }
        if (sortBy === "price_asc") {
          return a.price - b.price;
        }
        if (sortBy === "price_desc") {
          return b.price - a.price;
        }
        if (sortBy === "sku") {
          return a.sku.localeCompare(b.sku);
        }
        if (a.isAvailable !== b.isAvailable) {
          return a.isAvailable ? -1 : 1;
        }
        return a.sku.localeCompare(b.sku);
      });
  }, [products, searchQuery, selectedCategory, availabilityFilter, sortBy]);

  const totalPages = Math.max(1, Math.ceil(filteredProducts.length / pageSize));
  const paginatedProducts = useMemo(() => {
    const start = (currentPage - 1) * pageSize;
    return filteredProducts.slice(start, start + pageSize);
  }, [filteredProducts, currentPage, pageSize]);

  useEffect(() => {
    setCurrentPage(1);
  }, [searchQuery, selectedCategory, availabilityFilter, sortBy]);

  // Actions
  const handleToggleAvailability = async (
    product: Product,
    e?: React.MouseEvent
  ) => {
    if (e) e.stopPropagation();
    if (!canManage || mutatingId) return;
    setMutatingId(product.id);
    try {
      const updated = await catalogService.toggleAvailability(
        product.id,
        !product.isAvailable
      );
      await loadCatalog(true);
      showToast(
        `${updated.name} availability is now ${
          updated.isAvailable ? "ON (Storefront Open)" : "OFF (Restocking)"
        }`
      );
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : "Failed to update availability.",
        true
      );
    } finally {
      setMutatingId(null);
    }
  };

  const handleToggleCategoryVisibility = async (
    cat: ProductCategory,
    e: React.MouseEvent
  ) => {
    e.stopPropagation();
    if (!canManage || mutatingId) return;
    setMutatingId(cat.id);
    try {
      const updated = await catalogService.updateCategory(cat.id, {
        isVisible: !cat.isVisible,
      });
      await loadCatalog(true);
      showToast(
        `Category '${updated.name}' is now ${
          updated.isVisible ? "visible" : "hidden"
        } on retailer storefront.`
      );
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : "Failed to update category.",
        true
      );
    } finally {
      setMutatingId(null);
    }
  };

  const handleOpenAddDrawer = () => {
    if (!canManage) return;
    setEditingProduct(null);
    setIsDrawerOpen(true);
  };

  const handleOpenEditDrawer = (product: Product, e?: React.MouseEvent) => {
    if (e) e.stopPropagation();
    if (!canManage) return;
    setEditingProduct(product);
    setIsDrawerOpen(true);
  };

  const handleOpenDetailModal = (product: Product) => {
    setSelectedProductForDetail(product);
  };

  const handleDeleteProduct = async (product: Product, e: React.MouseEvent) => {
    e.stopPropagation();
    if (!canManage || mutatingId) return;
    const confirmed = window.confirm(
      `Are you sure you want to remove "${product.name}" (${product.sku}) from active dairy line items?\n\nNote: Products referenced by historical orders or invoices cannot be deleted; set them to Inactive instead.`
    );
    if (!confirmed) return;

    setMutatingId(product.id);
    try {
      await catalogService.deleteProduct(product.id);
      await loadCatalog(true);
      showToast(`Removed product "${product.name}" from catalog.`);
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : "Failed to delete product.",
        true
      );
    } finally {
      setMutatingId(null);
    }
  };

  const handleDuplicateProduct = async (
    product: Product,
    e: React.MouseEvent
  ) => {
    e.stopPropagation();
    if (!canManage || mutatingId) return;
    setMutatingId(product.id);
    try {
      const created = await catalogService.createProduct({
        name: `${product.name} (Copy)`,
        description: product.description,
        categoryId: product.categoryId,
        imageUrl: product.imageUrl || null,
        packSize: product.packSize,
        unit: product.unit,
        price: product.price,
        unitsPerCrate: product.unitsPerCrate,
        minimumQuantity: product.minimumQuantity,
        quantityIncrement: product.quantityIncrement,
        isAvailable: false,
        isActive: true,
        fatPercentage: product.fatPercentage ?? null,
        snfPercentage: product.snfPercentage ?? null,
        stockInCrates: product.stockInCrates ?? 0,
        batchCode: product.batchCode ? `${product.batchCode}-CPY` : null,
        storageCondition: product.storageCondition ?? null,
      });
      await loadCatalog(true);
      showToast(`Duplicated "${product.name}" as ${created.sku}`);
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : "Failed to duplicate product.",
        true
      );
    } finally {
      setMutatingId(null);
    }
  };

  const handleSaveProduct = async (productData: CatalogProductInput) => {
    if (editingProduct) {
      const updated = await catalogService.updateProduct(
        editingProduct.id,
        productData
      );
      await loadCatalog(true);
      showToast(`Successfully updated "${updated.name}"`);
    } else {
      const created = await catalogService.createProduct(productData);
      await loadCatalog(true);
      showToast(`Added new product "${created.name}" (${created.sku})`);
    }
    setEditingProduct(null);
  };

  const handleCreateCategory = async (name: string, description: string) => {
    const created = await catalogService.createCategory({
      name,
      description: description || null,
      displayOrder: categories.length + 1,
      isVisible: true,
    });
    await loadCatalog(true);
    showToast(`Category "${created.name}" created.`);
  };

  const handleUpdateCategory = async (
    id: string,
    updates: Partial<ProductCategory>
  ) => {
    await catalogService.updateCategory(id, {
      name: updates.name,
      description: updates.description,
      isVisible: updates.isVisible,
      displayOrder: updates.displayOrder,
    });
    await loadCatalog(true);
    showToast("Category updated.");
  };

  const handleDeleteCategory = async (id: string) => {
    const category = categories.find((c) => c.id === id);
    if (!category) return;
    const catProducts = products.filter((p) => p.categoryId === id);
    if (catProducts.length > 0) {
      throw new Error(
        `Cannot delete "${category.name}" because ${catProducts.length} items are still in it.`
      );
    }
    const confirmed = window.confirm(`Delete category "${category.name}"?`);
    if (!confirmed) return;

    await catalogService.deleteCategory(id);
    await loadCatalog(true);
    showToast(`Category "${category.name}" deleted.`);
  };

  const exportCatalogCsv = () => {
    downloadCsvFile(
      `yog_milk_products_${new Date().toISOString().slice(0, 10)}.csv`,
      [
        "ID",
        "SKU",
        "Product Name",
        "Category",
        "Pack Size",
        "Price (INR)",
        "Units per Crate",
        "Fat %",
        "SNF %",
        "In Stock",
        "Active",
      ],
      filteredProducts.map((p) => [
        p.id,
        p.sku,
        p.name,
        p.categoryName,
        p.packSize,
        p.price.toFixed(2),
        p.unitsPerCrate,
        p.fatPercentage ?? "",
        p.snfPercentage ?? "",
        p.isAvailable ? "YES" : "NO",
        p.isActive ? "YES" : "NO",
      ])
    );
    showToast(`Downloaded CSV with ${filteredProducts.length} products.`);
  };

  if (isLoading) {
    return (
      <div className="space-y-6 pb-12 animate-pulse">
        <div className="h-16 rounded-xl bg-white border border-dairy-subtle" />
        <div className="grid grid-cols-2 sm:grid-cols-4 gap-3.5">
          {Array.from({ length: 4 }).map((_, idx) => (
            <div
              key={idx}
              className="h-24 rounded-xl bg-white border border-dairy-subtle"
            />
          ))}
        </div>
        <div className="h-24 rounded-2xl bg-dairy-surface-low border border-dairy-subtle" />
        <div className="h-80 rounded-2xl bg-white border border-dairy-subtle" />
      </div>
    );
  }

  return (
    <div className="space-y-6 pb-12 animate-in fade-in duration-300">
      {/* Toast Notification Banner */}
      {toastMessage && (
        <div
          className={cn(
            "fixed bottom-6 right-6 z-50 flex items-center gap-2.5 px-4 py-3 rounded-xl text-white shadow-xl text-xs font-semibold animate-in slide-in-from-bottom-5",
            toastIsError ? "bg-rose-700" : "bg-primary"
          )}
        >
          {toastIsError ? (
            <AlertCircle className="h-4 w-4 text-white shrink-0" />
          ) : (
            <CheckCircle2 className="h-4 w-4 text-emerald-400 shrink-0" />
          )}
          <span>{toastMessage}</span>
        </div>
      )}

      {/* Top Header Banner */}
      <div className="flex flex-col md:flex-row md:items-center justify-between gap-4 pb-4 border-b border-dairy-subtle">
        <div>
          <div className="flex items-center gap-2 mb-1">
            <span className="text-[11px] font-bold uppercase tracking-wider text-secondary">
              Morning Dawn Supply Chain
            </span>
            <span className="w-1.5 h-1.5 rounded-full bg-secondary"></span>
            <span className="text-xs text-muted-foreground">
              Live Supabase Catalog
            </span>
          </div>
          <h1 className="font-serif text-2xl md:text-3xl font-bold text-primary tracking-tight">
            Products &amp; Inventory Catalog
          </h1>
          <p className="text-xs text-muted-foreground mt-1">
            Manage daily Vedic dairy harvests, pack rules, dawn availability,
            and batch wholesale pricing.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-3">
          <button
            type="button"
            disabled={isRefreshing}
            onClick={() => void loadCatalog(true)}
            className="h-10 px-3.5 rounded-xl bg-white border border-dairy-subtle text-primary text-xs font-bold flex items-center gap-2 hover:bg-dairy-surface-low transition-all shadow-xs disabled:opacity-50"
          >
            <RefreshCw
              className={cn("h-4 w-4", isRefreshing && "animate-spin")}
            />
            <span>Refresh</span>
          </button>

          {canManage ? (
            <>
              <button
                type="button"
                onClick={() => setIsCategoryModalOpen(true)}
                className="h-10 px-4 rounded-xl bg-white border border-dairy-subtle text-dairy-dark text-xs font-bold flex items-center gap-2 hover:bg-dairy-surface-low transition-all shadow-xs"
              >
                <FolderTree className="h-4 w-4 text-muted-foreground" />
                <span>Manage Categories</span>
              </button>

              <button
                type="button"
                onClick={handleOpenAddDrawer}
                className="h-10 px-5 rounded-xl bg-primary hover:bg-primary-container text-white text-xs font-bold flex items-center gap-2 shadow-md transition-all active:scale-95"
              >
                <PlusCircle className="h-4 w-4" />
                <span>+ Add Product</span>
              </button>
            </>
          ) : (
            <span className="h-10 px-3.5 rounded-xl bg-dairy-surface-low border border-dairy-subtle text-muted-foreground text-xs font-semibold flex items-center">
              Read-only Catalog Access
            </span>
          )}
        </div>
      </div>

      {loadError && (
        <div className="rounded-xl border border-rose-200 bg-rose-50 px-4 py-3 text-xs text-rose-800 flex items-center justify-between gap-3">
          <div className="flex items-center gap-2">
            <AlertCircle className="h-4 w-4 text-rose-600 shrink-0" />
            <span>{loadError}</span>
          </div>
          <button
            type="button"
            onClick={() => void loadCatalog(false)}
            className="font-bold underline shrink-0"
          >
            Retry
          </button>
        </div>
      )}

      {/* KPI Overview Strip */}
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-3.5">
        <div className="p-3.5 rounded-xl bg-white border border-dairy-subtle shadow-xs">
          <div className="flex items-center justify-between text-muted-foreground mb-1">
            <span className="text-[11px] font-semibold uppercase tracking-wider">
              Total Dairy SKUs
            </span>
            <Package className="h-4 w-4 text-primary" />
          </div>
          <div className="text-xl font-bold font-mono text-primary">
            {totalSkuCount} SKUs
          </div>
          <p className="text-[11px] text-muted-foreground mt-0.5">
            {activeCount} active in daily harvest
          </p>
        </div>

        <div className="p-3.5 rounded-xl bg-emerald-50/70 border border-emerald-200/80 shadow-xs">
          <div className="flex items-center justify-between text-emerald-800 mb-1">
            <span className="text-[11px] font-semibold uppercase tracking-wider">
              Live Available
            </span>
            <CheckCircle2 className="h-4 w-4 text-emerald-600" />
          </div>
          <div className="text-xl font-bold font-mono text-emerald-700">
            {availableCount} SKUs
          </div>
          <p className="text-[11px] text-emerald-700 mt-0.5">
            Open for retailer orders
          </p>
        </div>

        <div className="p-3.5 rounded-xl bg-amber-50/70 border border-amber-200/80 shadow-xs">
          <div className="flex items-center justify-between text-amber-800 mb-1">
            <span className="text-[11px] font-semibold uppercase tracking-wider">
              Restocking / Off
            </span>
            <XCircle className="h-4 w-4 text-amber-600" />
          </div>
          <div className="text-xl font-bold font-mono text-amber-700">
            {unavailableCount} SKUs
          </div>
          <p className="text-[11px] text-amber-700 mt-0.5">
            Sold out / morning batch prep
          </p>
        </div>

        <div className="p-3.5 rounded-xl bg-white border border-dairy-subtle shadow-xs">
          <div className="flex items-center justify-between text-muted-foreground mb-1">
            <span className="text-[11px] font-semibold uppercase tracking-wider">
              Storefront Segments
            </span>
            <Layers className="h-4 w-4 text-secondary" />
          </div>
          <div className="text-xl font-bold font-mono text-primary">
            {categories.length} Categories
          </div>
          <p className="text-[11px] text-muted-foreground mt-0.5">
            All direct non-GST agricultural
          </p>
        </div>
      </div>

      {/* Categories Filter Tabs Ribbon */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 overflow-x-auto pb-1">
        <div className="flex items-center gap-2 overflow-x-auto py-1">
          <button
            type="button"
            onClick={() => setSelectedCategory("all")}
            className={cn(
              "px-3.5 py-1.5 rounded-full text-xs font-semibold shrink-0 transition-all flex items-center gap-1.5",
              selectedCategory === "all"
                ? "bg-primary text-white shadow-xs"
                : "bg-white border border-dairy-subtle text-muted-foreground hover:text-dairy-dark hover:bg-dairy-surface-low"
            )}
          >
            <span>All Categories</span>
            <span
              className={cn(
                "px-1.5 py-0.2 rounded-full text-[10px] font-mono",
                selectedCategory === "all"
                  ? "bg-white/20 text-white"
                  : "bg-dairy-surface text-muted-foreground"
              )}
            >
              {categoryCounts.all || 0}
            </span>
          </button>

          {categories.map((cat) => (
            <button
              key={cat.id}
              type="button"
              onClick={() => setSelectedCategory(cat.id)}
              className={cn(
                "px-3.5 py-1.5 rounded-full text-xs font-semibold shrink-0 transition-all flex items-center gap-1.5",
                selectedCategory === cat.id
                  ? "bg-primary text-white shadow-xs"
                  : "bg-white border border-dairy-subtle text-muted-foreground hover:text-dairy-dark hover:bg-dairy-surface-low"
              )}
            >
              <span>{cat.name}</span>
              <span
                className={cn(
                  "px-1.5 py-0.2 rounded-full text-[10px] font-mono",
                  selectedCategory === cat.id
                    ? "bg-white/20 text-white"
                    : "bg-dairy-surface text-muted-foreground"
                )}
              >
                {categoryCounts[cat.id] || 0}
              </span>
            </button>
          ))}
        </div>

        <div className="flex items-center gap-2 shrink-0 self-end sm:self-auto text-xs text-muted-foreground">
          <ArrowUpDown className="h-3.5 w-3.5 text-muted-foreground" />
          <span>Sort:</span>
          <select
            value={sortBy}
            onChange={(e) => setSortBy(e.target.value)}
            className="bg-white border border-dairy-subtle rounded-lg text-xs py-1.5 pl-2 pr-7 text-dairy-dark focus:ring-1 focus:ring-primary focus:outline-none"
          >
            <option value="priority">
              Dispatch Priority (Available first)
            </option>
            <option value="name_asc">Product Name (A-Z)</option>
            <option value="price_asc">Pack Price (Low to High)</option>
            <option value="price_desc">Pack Price (High to Low)</option>
            <option value="sku">SKU Code</option>
          </select>
        </div>
      </div>

      {/* Storefront Category Display Ribbon */}
      <section className="bg-dairy-surface-low border border-dairy-subtle rounded-2xl p-4 shadow-xs">
        <div className="flex items-center justify-between mb-3">
          <div className="flex items-center gap-2">
            <FolderTree className="h-4 w-4 text-primary" />
            <span className="font-bold text-xs text-dairy-dark">
              Storefront Category Display &amp; Visibility
            </span>
            <span className="text-[11px] text-muted-foreground hidden sm:inline">
              (Live categories visible to retailers during ordering window)
            </span>
          </div>
          {canManage && (
            <button
              type="button"
              onClick={() => setIsCategoryModalOpen(true)}
              className="text-primary font-bold text-xs hover:underline flex items-center gap-1"
            >
              <PlusCircle className="h-3.5 w-3.5" />
              <span>+ Manage Categories</span>
            </button>
          )}
        </div>

        <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-5 gap-2.5">
          {categories.map((cat, idx) => (
            <div
              key={cat.id}
              className="flex items-center justify-between bg-white border border-dairy-subtle/80 rounded-xl px-3 py-2 text-xs shadow-2xs"
            >
              <div className="flex items-center gap-1.5 truncate">
                <span className="text-[11px] font-mono text-muted-foreground font-bold">
                  {idx + 1}.
                </span>
                <span className="font-semibold text-dairy-dark truncate">
                  {cat.name}
                </span>
                <span className="text-[10px] text-muted-foreground font-mono">
                  ({categoryCounts[cat.id] || 0})
                </span>
              </div>
              {canManage ? (
                <button
                  type="button"
                  disabled={mutatingId === cat.id}
                  onClick={(e) => void handleToggleCategoryVisibility(cat, e)}
                  title={
                    cat.isVisible
                      ? "Storefront visible (Click to hide)"
                      : "Hidden on storefront (Click to show)"
                  }
                  className={cn(
                    "p-1 rounded-md transition-colors shrink-0 disabled:opacity-50",
                    cat.isVisible
                      ? "text-emerald-700 hover:bg-emerald-50"
                      : "text-zinc-400 hover:bg-zinc-100"
                  )}
                >
                  {cat.isVisible ? (
                    <Eye className="h-3.5 w-3.5" />
                  ) : (
                    <EyeOff className="h-3.5 w-3.5" />
                  )}
                </button>
              ) : (
                <span className="text-[10px] text-muted-foreground shrink-0">
                  {cat.isVisible ? "Visible" : "Hidden"}
                </span>
              )}
            </div>
          ))}
        </div>
      </section>

      {/* Main Inventory Card */}
      <div className="bg-white rounded-2xl border border-dairy-subtle shadow-xs overflow-hidden">
        <div className="p-4 sm:px-6 sm:py-4 border-b border-dairy-subtle flex flex-col md:flex-row md:items-center justify-between gap-4 bg-white">
          <div className="flex items-center gap-3">
            <h2 className="font-serif text-lg font-bold text-primary">
              Active Dairy Line Items
            </h2>
            <span className="text-[11px] font-bold px-2.5 py-0.5 rounded-full bg-secondary/10 text-secondary">
              {filteredProducts.length} SKUs Listed
            </span>
          </div>

          <div className="flex flex-wrap items-center gap-3">
            <div className="relative w-full sm:w-64">
              <Search className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
              <input
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Search name, SKU, unit..."
                className="w-full pl-9 pr-3 py-1.5 text-xs rounded-xl border border-dairy-subtle bg-dairy-surface-low/50 text-dairy-dark placeholder:text-muted-foreground focus:outline-none focus:ring-1 focus:ring-primary"
              />
            </div>

            <select
              value={availabilityFilter}
              onChange={(e) => setAvailabilityFilter(e.target.value)}
              className="bg-dairy-surface-low/50 border border-dairy-subtle rounded-xl text-xs py-1.5 px-3 text-dairy-dark focus:outline-none focus:ring-1 focus:ring-primary"
            >
              <option value="all">All Availability</option>
              <option value="available">Available Only</option>
              <option value="unavailable">Unavailable Only</option>
            </select>

            <div className="hidden lg:flex items-center gap-2 text-xs text-muted-foreground border-l border-dairy-subtle pl-3">
              <ThermometerSnowflake className="h-3.5 w-3.5 text-emerald-600" />
              <span>
                Cold-Chain:{" "}
                <strong className="text-emerald-700">3.8°C Nominal</strong>
              </span>
            </div>

            <button
              type="button"
              onClick={exportCatalogCsv}
              className="p-1.5 text-muted-foreground hover:text-dairy-dark hover:bg-dairy-surface-low rounded-lg transition-colors"
              title="Export CSV"
            >
              <Download className="h-4 w-4" />
            </button>
          </div>
        </div>

        {/* Products Table */}
        <div className="overflow-x-auto">
          <table className="w-full text-left border-collapse">
            <thead>
              <tr className="bg-dairy-surface-low text-muted-foreground text-[11px] uppercase tracking-wider font-semibold border-b border-dairy-subtle">
                <th className="py-3 px-6">Product &amp; SKU</th>
                <th className="py-3 px-4">Category</th>
                <th className="py-3 px-4">Pack &amp; Unit</th>
                <th className="py-3 px-4">Wholesale Price (₹)</th>
                <th className="py-3 px-4">Order Min / Step</th>
                <th className="py-3 px-4">Live Availability</th>
                <th className="py-3 px-4">Batch Status</th>
                <th className="py-3 px-6 text-right">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-dairy-subtle text-xs">
              {paginatedProducts.length === 0 ? (
                <tr>
                  <td
                    colSpan={8}
                    className="py-12 text-center text-muted-foreground"
                  >
                    <Package className="h-10 w-10 text-muted-foreground/40 mx-auto mb-2" />
                    <p className="font-semibold text-dairy-dark text-sm">
                      {products.length === 0
                        ? "No products in catalog yet"
                        : "No dairy products found"}
                    </p>
                    <p className="text-xs text-muted-foreground mt-0.5">
                      {products.length === 0
                        ? "Add your first dairy SKU using the + Add Product button."
                        : "Try adjusting your search terms or category filters."}
                    </p>
                  </td>
                </tr>
              ) : (
                paginatedProducts.map((p) => {
                  const packTotal = p.price * p.unitsPerCrate;
                  return (
                    <tr
                      key={p.id}
                      onClick={() => handleOpenDetailModal(p)}
                      className={cn(
                        "hover:bg-dairy-surface-low/70 transition-colors cursor-pointer group",
                        !p.isAvailable && "bg-dairy-surface/40"
                      )}
                    >
                      <td className="py-3.5 px-6">
                        <div className="flex items-center gap-3">
                          <div className="w-12 h-12 rounded-xl overflow-hidden border border-dairy-subtle bg-white shrink-0 flex items-center justify-center">
                            {p.imageUrl ? (
                              <img
                                src={p.imageUrl}
                                alt={p.name}
                                className={cn(
                                  "w-full h-full object-cover transition-transform group-hover:scale-105",
                                  !p.isAvailable && "grayscale-40 opacity-75"
                                )}
                              />
                            ) : (
                              <Package className="h-5 w-5 text-muted-foreground" />
                            )}
                          </div>
                          <div>
                            <div className="font-bold text-dairy-dark text-xs sm:text-sm group-hover:text-primary transition-colors">
                              {p.name}
                            </div>
                            <div className="text-[11px] font-mono text-muted-foreground">
                              SKU: {p.sku}
                            </div>
                          </div>
                        </div>
                      </td>

                      <td className="py-3.5 px-4">
                        <span className="inline-flex items-center px-2 py-0.5 rounded-md text-[11px] font-medium bg-dairy-surface text-dairy-dark border border-dairy-subtle/50">
                          {p.categoryName}
                        </span>
                      </td>

                      <td className="py-3.5 px-4">
                        <div className="font-bold text-dairy-dark">
                          {p.packSize}
                        </div>
                        <div className="text-[11px] text-muted-foreground">
                          {p.unit}
                        </div>
                      </td>

                      <td className="py-3.5 px-4 font-mono">
                        <div className="font-bold text-dairy-dark">
                          ₹{p.price.toFixed(2)}{" "}
                          <span className="text-[10px] text-muted-foreground font-sans font-normal">
                            / unit
                          </span>
                        </div>
                        <div className="text-[10px] text-muted-foreground">
                          ₹{packTotal.toFixed(2)} / pack
                        </div>
                      </td>

                      <td className="py-3.5 px-4">
                        <span className="font-semibold text-dairy-dark">
                          Min {p.minimumQuantity}
                        </span>{" "}
                        <span className="text-muted-foreground">
                          · Step {p.quantityIncrement}
                        </span>
                      </td>

                      <td
                        className="py-3.5 px-4"
                        onClick={(e) => e.stopPropagation()}
                      >
                        {canManage ? (
                          <button
                            type="button"
                            disabled={mutatingId === p.id}
                            onClick={(e) => void handleToggleAvailability(p, e)}
                            title="Click to toggle storefront ordering availability"
                            className={cn(
                              "inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-[11px] font-bold border transition-all active:scale-95 disabled:opacity-50",
                              p.isAvailable
                                ? "bg-emerald-50 text-emerald-800 border-emerald-300 hover:bg-emerald-100"
                                : "bg-zinc-100 text-zinc-600 border-zinc-300 hover:bg-zinc-200"
                            )}
                          >
                            <span
                              className={cn(
                                "w-2 h-2 rounded-full",
                                p.isAvailable ? "bg-emerald-600" : "bg-zinc-400"
                              )}
                            />
                            <span>
                              {p.isAvailable ? "Available ON" : "Available OFF"}
                            </span>
                          </button>
                        ) : (
                          <span
                            className={cn(
                              "inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-[11px] font-bold border",
                              p.isAvailable
                                ? "bg-emerald-50 text-emerald-800 border-emerald-300"
                                : "bg-zinc-100 text-zinc-600 border-zinc-300"
                            )}
                          >
                            {p.isAvailable ? "Available ON" : "Available OFF"}
                          </span>
                        )}
                      </td>

                      <td className="py-3.5 px-4">
                        {p.isActive ? (
                          <span className="inline-flex items-center px-2 py-0.5 rounded-full text-[10px] font-bold bg-emerald-50 text-emerald-700 border border-emerald-200">
                            ● Active Harvest
                          </span>
                        ) : (
                          <span className="inline-flex items-center px-2 py-0.5 rounded-full text-[10px] font-bold bg-amber-50 text-amber-700 border border-amber-200">
                            Inactive / Archived
                          </span>
                        )}
                        {p.batchCode && (
                          <div className="text-[9px] font-mono text-muted-foreground mt-0.5">
                            {p.batchCode}
                          </div>
                        )}
                      </td>

                      <td
                        className="py-3.5 px-6 text-right space-x-1"
                        onClick={(e) => e.stopPropagation()}
                      >
                        <button
                          type="button"
                          onClick={() => handleOpenDetailModal(p)}
                          className="p-1.5 rounded-lg text-muted-foreground hover:text-dairy-dark hover:bg-dairy-surface-low transition-colors"
                          title="View Specifications & Snapshot Data"
                        >
                          <Eye className="h-4 w-4" />
                        </button>
                        {canManage && (
                          <>
                            <button
                              type="button"
                              onClick={(e) => handleOpenEditDrawer(p, e)}
                              className="p-1.5 rounded-lg text-primary hover:bg-primary/10 transition-colors"
                              title="Edit Product Details & Rates"
                            >
                              <Edit2 className="h-4 w-4" />
                            </button>
                            <button
                              type="button"
                              disabled={mutatingId === p.id}
                              onClick={(e) => void handleDuplicateProduct(p, e)}
                              className="p-1.5 rounded-lg text-muted-foreground hover:text-dairy-dark hover:bg-dairy-surface-low transition-colors disabled:opacity-50"
                              title="Duplicate SKU"
                            >
                              <Copy className="h-4 w-4" />
                            </button>
                            <button
                              type="button"
                              disabled={mutatingId === p.id}
                              onClick={(e) => void handleDeleteProduct(p, e)}
                              className="p-1.5 rounded-lg text-red-500 hover:text-red-700 hover:bg-red-50 transition-colors disabled:opacity-50"
                              title="Delete SKU"
                            >
                              <Trash2 className="h-4 w-4" />
                            </button>
                          </>
                        )}
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>

        {/* Table Pagination & Footer */}
        <div className="px-6 py-4 border-t border-dairy-subtle flex flex-col sm:flex-row items-center justify-between gap-3 bg-white text-xs text-muted-foreground">
          <div>
            Showing{" "}
            <strong className="text-dairy-dark">
              {paginatedProducts.length}
            </strong>{" "}
            of{" "}
            <strong className="text-dairy-dark">
              {filteredProducts.length}
            </strong>{" "}
            dairy items
          </div>

          <div className="flex items-center gap-1.5">
            <button
              type="button"
              onClick={() => setCurrentPage((p) => Math.max(1, p - 1))}
              disabled={currentPage === 1}
              className="p-1.5 rounded-lg border border-dairy-subtle text-dairy-dark hover:bg-dairy-surface-low disabled:opacity-40 disabled:cursor-not-allowed transition-colors"
              title="Previous Page"
            >
              <ChevronLeft className="h-4 w-4" />
            </button>

            <span className="px-3 py-1 rounded-lg bg-primary text-white font-bold text-xs">
              Page {currentPage} of {totalPages}
            </span>

            <button
              type="button"
              onClick={() => setCurrentPage((p) => Math.min(totalPages, p + 1))}
              disabled={currentPage === totalPages}
              className="p-1.5 rounded-lg border border-dairy-subtle text-dairy-dark hover:bg-dairy-surface-low disabled:opacity-40 disabled:cursor-not-allowed transition-colors"
              title="Next Page"
            >
              <ChevronRight className="h-4 w-4" />
            </button>
          </div>
        </div>
      </div>

      {/* Snapshot Protection Notice Footer */}
      <div className="p-4 rounded-xl bg-dairy-surface-low border border-dairy-subtle flex items-start gap-3">
        <ShieldCheck className="h-5 w-5 text-primary shrink-0 mt-0.5" />
        <div className="text-xs text-muted-foreground leading-relaxed">
          <p className="font-bold text-dairy-dark mb-0.5">
            Past Order Price Safety &amp; Non-GST Billing
          </p>
          <p>
            When you update a product price or pack size here, the new price
            applies only to new orders. Past orders and already-issued bills
            keep their original prices.
          </p>
        </div>
      </div>

      {/* Slide-over Product Drawer Modal (Create / Edit) */}
      {canManage && (
        <ProductDrawerModal
          product={editingProduct}
          categories={categories}
          isOpen={isDrawerOpen}
          onClose={() => {
            setIsDrawerOpen(false);
            setEditingProduct(null);
          }}
          onUploadImage={(file) => catalogService.uploadProductImage(file)}
          onSave={handleSaveProduct}
        />
      )}

      {/* Categories Management Modal */}
      {canManage && (
        <CategoryModal
          categories={categories}
          isOpen={isCategoryModalOpen}
          onClose={() => setIsCategoryModalOpen(false)}
          onCreateCategory={handleCreateCategory}
          onUpdateCategory={handleUpdateCategory}
          onDeleteCategory={handleDeleteCategory}
        />
      )}

      {/* Product Detail Specifications Modal */}
      {selectedProductForDetail && (
        <ProductDetailModal
          product={selectedProductForDetail}
          isOpen={!!selectedProductForDetail}
          canEdit={canManage}
          onClose={() => setSelectedProductForDetail(null)}
          onEdit={() => {
            const p = selectedProductForDetail;
            setSelectedProductForDetail(null);
            handleOpenEditDrawer(p);
          }}
        />
      )}
    </div>
  );
}
