"use client";

import { useState, useEffect, useRef } from "react";
import {
  X,
  CheckCircle2,
  Image as ImageIcon,
  Package,
  Info,
  Upload,
  AlertCircle,
  RefreshCw,
} from "lucide-react";
import {
  CatalogProductInput,
  Product,
  ProductCategory,
} from "@/lib/contracts/product";

interface ProductDrawerModalProps {
  product?: Product | null;
  categories: ProductCategory[];
  isOpen: boolean;
  onClose: () => void;
  onUploadImage: (file: File) => Promise<string>;
  onSave: (productData: CatalogProductInput) => void | Promise<void>;
}

export function ProductDrawerModal({
  product,
  categories,
  isOpen,
  onClose,
  onUploadImage,
  onSave,
}: ProductDrawerModalProps) {
  const isEdit = !!product;
  const fileInputRef = useRef<HTMLInputElement | null>(null);

  const [name, setName] = useState("");
  const [sku, setSku] = useState("");
  const [description, setDescription] = useState("");
  const [categoryId, setCategoryId] = useState("");
  const [imageUrl, setImageUrl] = useState("");
  const [packSize, setPackSize] = useState("");
  const [unit, setUnit] = useState("");
  const [unitsPerCrate, setUnitsPerCrate] = useState("");
  const [price, setPrice] = useState("");
  const [minimumQuantity, setMinimumQuantity] = useState("1");
  const [quantityIncrement, setQuantityIncrement] = useState("1");
  const [isAvailable, setIsAvailable] = useState(true);
  const [isActive, setIsActive] = useState(true);
  const [fatPercentage, setFatPercentage] = useState("");
  const [snfPercentage, setSnfPercentage] = useState("");
  const [batchCode, setBatchCode] = useState("");
  const [storageCondition, setStorageCondition] = useState("");

  const [isUploading, setIsUploading] = useState(false);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [localError, setLocalError] = useState<string | null>(null);

  useEffect(() => {
    if (!isOpen) return;
    setLocalError(null);
    if (product) {
      setName(product.name);
      setSku(product.sku);
      setDescription(product.description);
      setCategoryId(product.categoryId);
      setImageUrl(product.imageUrl || "");
      setPackSize(product.packSize);
      setUnit(product.unit);
      setUnitsPerCrate(String(product.unitsPerCrate || 1));
      setPrice(String(product.price));
      setMinimumQuantity(String(product.minimumQuantity));
      setQuantityIncrement(String(product.quantityIncrement));
      setIsAvailable(product.isAvailable);
      setIsActive(product.isActive);
      setFatPercentage(
        product.fatPercentage !== undefined ? String(product.fatPercentage) : ""
      );
      setSnfPercentage(
        product.snfPercentage !== undefined ? String(product.snfPercentage) : ""
      );
      setBatchCode(product.batchCode || "");
      setStorageCondition(product.storageCondition || "");
    } else {
      setName("");
      setSku("");
      setDescription("");
      setCategoryId(categories[0]?.id || "");
      setImageUrl("");
      setPackSize("");
      setUnit("");
      setUnitsPerCrate("");
      setPrice("");
      setMinimumQuantity("1");
      setQuantityIncrement("1");
      setIsAvailable(true);
      setIsActive(true);
      setFatPercentage("");
      setSnfPercentage("");
      setBatchCode("");
      setStorageCondition("");
    }
  }, [product, categories, isOpen]);

  if (!isOpen) return null;

  const handleFileChange = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    setLocalError(null);
    setIsUploading(true);
    try {
      const publicUrl = await onUploadImage(file);
      setImageUrl(publicUrl);
    } catch (err) {
      setLocalError(
        err instanceof Error ? err.message : "Failed to upload product image."
      );
    } finally {
      setIsUploading(false);
      if (fileInputRef.current) {
        fileInputRef.current.value = "";
      }
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (isSubmitting || isUploading) return;

    setLocalError(null);
    if (!categoryId) {
      setLocalError("Please create or select a product category first.");
      return;
    }

    const parsedPrice = parseFloat(price);
    const parsedUnitsPerCrate = parseInt(unitsPerCrate, 10);
    const parsedMinQty = parseInt(minimumQuantity, 10);
    const parsedStepQty = parseInt(quantityIncrement, 10);

    if (Number.isNaN(parsedPrice) || parsedPrice < 0) {
      setLocalError("Wholesale price must be 0 or greater.");
      return;
    }
    if (Number.isNaN(parsedUnitsPerCrate) || parsedUnitsPerCrate < 1) {
      setLocalError("Units per crate must be at least 1.");
      return;
    }

    const payload: CatalogProductInput = {
      ...(isEdit ? {} : sku.trim() ? { sku: sku.trim().toUpperCase() } : {}),
      name: name.trim(),
      description: description.trim(),
      categoryId,
      imageUrl: imageUrl.trim() || null,
      packSize: packSize.trim(),
      unit: unit.trim(),
      price: parsedPrice,
      unitsPerCrate: parsedUnitsPerCrate,
      minimumQuantity: Math.max(1, parsedMinQty || 1),
      quantityIncrement: Math.max(1, parsedStepQty || 1),
      isAvailable,
      isActive,
      fatPercentage:
        fatPercentage.trim() !== "" ? parseFloat(fatPercentage) : null,
      snfPercentage:
        snfPercentage.trim() !== "" ? parseFloat(snfPercentage) : null,
      batchCode: batchCode.trim() || null,
      storageCondition: storageCondition.trim() || null,
    };

    setIsSubmitting(true);
    try {
      await onSave(payload);
      onClose();
    } catch (err) {
      setLocalError(
        err instanceof Error ? err.message : "Failed to save product."
      );
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <div className="fixed inset-0 z-50 flex justify-end bg-primary/40 backdrop-blur-xs transition-opacity animate-in fade-in">
      <div
        className="fixed inset-0"
        onClick={() => {
          if (!isSubmitting && !isUploading) onClose();
        }}
      />

      <aside className="relative z-10 w-full max-w-[540px] bg-white h-screen shadow-2xl flex flex-col border-l border-dairy-subtle animate-in slide-in-from-right duration-200">
        {/* Drawer Header */}
        <div className="px-6 py-4 bg-dairy-surface-low border-b border-dairy-subtle flex items-center justify-between sticky top-0 z-20">
          <div>
            <div className="flex items-center gap-2 mb-0.5">
              <span className="text-[10px] uppercase font-bold tracking-wider text-secondary">
                Dairy Catalog Master
              </span>
              <span className="w-1.5 h-1.5 rounded-full bg-secondary" />
              <span className="text-[11px] text-muted-foreground font-mono">
                {isEdit ? product?.sku : "Auto / Custom SKU"}
              </span>
            </div>
            <h2 className="font-serif text-lg font-bold text-primary">
              {isEdit ? `Edit: ${product?.name}` : "Add New Dairy Product SKU"}
            </h2>
          </div>
          <button
            type="button"
            disabled={isSubmitting || isUploading}
            onClick={onClose}
            className="p-1.5 rounded-xl text-muted-foreground hover:text-dairy-dark hover:bg-white transition-colors disabled:opacity-50"
          >
            <X className="h-5 w-5" />
          </button>
        </div>

        {/* Scrollable Form Body */}
        <form
          onSubmit={handleSubmit}
          className="flex-1 overflow-y-auto p-6 space-y-5"
        >
          {localError && (
            <div className="p-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-800 text-xs flex items-start gap-2">
              <AlertCircle className="h-4 w-4 text-rose-600 shrink-0 mt-0.5" />
              <span>{localError}</span>
            </div>
          )}

          {/* Section 1: Core Details */}
          <div className="space-y-4">
            {!isEdit && (
              <div>
                <label className="block text-xs font-bold text-dairy-dark mb-1">
                  SKU Code (Optional — auto-generated if blank)
                </label>
                <input
                  type="text"
                  value={sku}
                  disabled={isSubmitting}
                  onChange={(e) => setSku(e.target.value)}
                  placeholder="e.g. YM-PRD-001"
                  className="w-full h-10 px-3.5 rounded-xl border border-dairy-subtle bg-white text-xs font-mono text-dairy-dark focus:border-primary outline-none"
                />
              </div>
            )}

            <div>
              <label className="block text-xs font-bold text-dairy-dark mb-1">
                Product Name <span className="text-rose-500">*</span>
              </label>
              <input
                type="text"
                required
                disabled={isSubmitting}
                value={name}
                onChange={(e) => setName(e.target.value)}
                placeholder="e.g. Gir Cow A2 Milk 1L Pouch"
                className="w-full h-11 px-3.5 rounded-xl border border-dairy-subtle bg-white text-xs font-semibold text-dairy-dark focus:border-primary outline-none"
              />
            </div>

            <div>
              <label className="block text-xs font-bold text-dairy-dark mb-1">
                Product Category <span className="text-rose-500">*</span>
              </label>
              <select
                value={categoryId}
                disabled={isSubmitting}
                onChange={(e) => setCategoryId(e.target.value)}
                className="w-full h-11 px-3.5 rounded-xl border border-dairy-subtle bg-dairy-surface-low text-xs font-semibold text-dairy-dark focus:border-primary outline-none cursor-pointer"
              >
                {categories.length === 0 ? (
                  <option value="">No categories available</option>
                ) : (
                  categories.map((c) => (
                    <option key={c.id} value={c.id}>
                      {c.name}
                    </option>
                  ))
                )}
              </select>
            </div>

            <div>
              <label className="block text-xs font-bold text-dairy-dark mb-1">
                Product Description
              </label>
              <textarea
                rows={3}
                disabled={isSubmitting}
                value={description}
                onChange={(e) => setDescription(e.target.value)}
                placeholder="Detailed commercial description, fat content, and storage guidelines..."
                className="w-full p-3 rounded-xl border border-dairy-subtle bg-white text-xs text-dairy-dark focus:border-primary outline-none leading-relaxed"
              />
            </div>
          </div>

          {/* Section 2: Supabase Storage Image Upload & Preview */}
          <div className="space-y-2 pt-2 border-t border-dairy-subtle">
            <label className="block text-xs font-bold text-dairy-dark">
              Product Photography &amp; Thumbnail (Supabase Storage)
            </label>
            <div className="border border-dairy-subtle rounded-2xl p-3 bg-dairy-surface-low flex items-center gap-3.5">
              <div className="w-16 h-16 rounded-xl overflow-hidden border border-dairy-subtle bg-white shrink-0 shadow-xs flex items-center justify-center">
                {imageUrl ? (
                  // eslint-disable-next-line @next/next/no-img-element
                  <img
                    src={imageUrl}
                    alt="Product preview"
                    className="w-full h-full object-cover"
                  />
                ) : (
                  <ImageIcon className="h-6 w-6 text-muted-foreground" />
                )}
              </div>

              <div className="flex-1 min-w-0 text-xs space-y-1.5">
                <p className="font-semibold text-dairy-dark truncate">
                  {imageUrl ? "Image attached" : "No image uploaded yet"}
                </p>
                <p className="text-[10px] text-muted-foreground">
                  JPEG, PNG, or WebP up to 5 MB (`product-images` bucket)
                </p>
                <div className="flex flex-wrap items-center gap-2">
                  <input
                    ref={fileInputRef}
                    type="file"
                    accept="image/jpeg,image/png,image/webp"
                    onChange={handleFileChange}
                    className="hidden"
                  />
                  <button
                    type="button"
                    disabled={isUploading || isSubmitting}
                    onClick={() => fileInputRef.current?.click()}
                    className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg bg-white border border-dairy-subtle text-xs font-bold text-primary hover:bg-primary/5 disabled:opacity-50"
                  >
                    {isUploading ? (
                      <RefreshCw className="h-3.5 w-3.5 animate-spin" />
                    ) : (
                      <Upload className="h-3.5 w-3.5" />
                    )}
                    <span>{isUploading ? "Uploading..." : "Upload Image"}</span>
                  </button>
                  {imageUrl && (
                    <button
                      type="button"
                      disabled={isUploading || isSubmitting}
                      onClick={() => setImageUrl("")}
                      className="text-[11px] font-semibold text-rose-600 hover:underline"
                    >
                      Remove
                    </button>
                  )}
                </div>
              </div>
            </div>
          </div>

          {/* Section 3: Packaging & Pricing Rules */}
          <div className="pt-2 border-t border-dairy-subtle space-y-4">
            <h3 className="font-serif text-sm font-bold text-primary flex items-center gap-2">
              <Package className="h-4 w-4 text-secondary" />
              Packaging &amp; Wholesale Pricing Rules
            </h3>

            <div className="grid grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-bold text-dairy-dark mb-1">
                  Pack Size <span className="text-rose-500">*</span>
                </label>
                <input
                  type="text"
                  required
                  disabled={isSubmitting}
                  value={packSize}
                  onChange={(e) => setPackSize(e.target.value)}
                  placeholder="e.g. Pack of 20"
                  className="w-full h-10 px-3 rounded-xl border border-dairy-subtle bg-white text-xs font-semibold text-dairy-dark focus:border-primary outline-none"
                />
              </div>

              <div>
                <label className="block text-xs font-bold text-dairy-dark mb-1">
                  Unit Description <span className="text-rose-500">*</span>
                </label>
                <input
                  type="text"
                  required
                  disabled={isSubmitting}
                  value={unit}
                  onChange={(e) => setUnit(e.target.value)}
                  placeholder="e.g. 1L pouch"
                  className="w-full h-10 px-3 rounded-xl border border-dairy-subtle bg-white text-xs font-semibold text-dairy-dark focus:border-primary outline-none"
                />
              </div>

              <div>
                <label className="block text-xs font-bold text-dairy-dark mb-1">
                  Wholesale Unit Rate (₹) <span className="text-rose-500">*</span>
                </label>
                <div className="relative">
                  <span className="absolute left-3 top-1/2 -translate-y-1/2 font-bold text-dairy-dark text-xs">
                    ₹
                  </span>
                  <input
                    type="number"
                    step="0.01"
                    min="0"
                    required
                    disabled={isSubmitting}
                    value={price}
                    onChange={(e) => setPrice(e.target.value)}
                    placeholder="0.00"
                    className="w-full h-10 pl-7 pr-3 rounded-xl border border-dairy-subtle bg-white text-xs font-mono font-bold text-dairy-dark focus:border-primary outline-none"
                  />
                </div>
              </div>

              <div>
                <label className="block text-xs font-bold text-dairy-dark mb-1">
                  Units per Crate <span className="text-rose-500">*</span>
                </label>
                <input
                  type="number"
                  min="1"
                  required
                  disabled={isSubmitting}
                  value={unitsPerCrate}
                  onChange={(e) => setUnitsPerCrate(e.target.value)}
                  placeholder="e.g. 20"
                  className="w-full h-10 px-3 rounded-xl border border-dairy-subtle bg-white text-xs font-mono font-semibold text-dairy-dark focus:border-primary outline-none"
                />
              </div>
            </div>

            <div className="grid grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-bold text-dairy-dark mb-1">
                  Minimum Order Qty
                </label>
                <input
                  type="number"
                  min="1"
                  required
                  disabled={isSubmitting}
                  value={minimumQuantity}
                  onChange={(e) => setMinimumQuantity(e.target.value)}
                  className="w-full h-10 px-3 rounded-xl border border-dairy-subtle bg-white text-xs font-mono font-semibold text-dairy-dark focus:border-primary outline-none"
                />
              </div>

              <div>
                <label className="block text-xs font-bold text-dairy-dark mb-1">
                  Quantity Step / Increment
                </label>
                <input
                  type="number"
                  min="1"
                  required
                  disabled={isSubmitting}
                  value={quantityIncrement}
                  onChange={(e) => setQuantityIncrement(e.target.value)}
                  className="w-full h-10 px-3 rounded-xl border border-dairy-subtle bg-white text-xs font-mono font-semibold text-dairy-dark focus:border-primary outline-none"
                />
              </div>

              <div>
                <label className="block text-xs font-bold text-dairy-dark mb-1">
                  Fat % (Optional)
                </label>
                <input
                  type="number"
                  step="0.1"
                  min="0"
                  max="100"
                  disabled={isSubmitting}
                  value={fatPercentage}
                  onChange={(e) => setFatPercentage(e.target.value)}
                  placeholder="e.g. 4.8"
                  className="w-full h-10 px-3 rounded-xl border border-dairy-subtle bg-white text-xs font-mono text-dairy-dark focus:border-primary outline-none"
                />
              </div>

              <div>
                <label className="block text-xs font-bold text-dairy-dark mb-1">
                  SNF % (Optional)
                </label>
                <input
                  type="number"
                  step="0.1"
                  min="0"
                  max="100"
                  disabled={isSubmitting}
                  value={snfPercentage}
                  onChange={(e) => setSnfPercentage(e.target.value)}
                  placeholder="e.g. 8.8"
                  className="w-full h-10 px-3 rounded-xl border border-dairy-subtle bg-white text-xs font-mono text-dairy-dark focus:border-primary outline-none"
                />
              </div>
            </div>
          </div>

          {/* Section 4: Live Storefront Availability & Active Status */}
          <div className="pt-2 border-t border-dairy-subtle space-y-3">
            <div className="p-3.5 rounded-xl bg-dairy-surface-low border border-dairy-subtle flex items-center justify-between">
              <div>
                <p className="font-bold text-xs text-dairy-dark">
                  Live Storefront Availability
                </p>
                <p className="text-[11px] text-muted-foreground">
                  Available for retailer order additions during open ordering
                  window
                </p>
              </div>
              <label className="relative inline-flex items-center cursor-pointer">
                <input
                  type="checkbox"
                  disabled={isSubmitting}
                  checked={isAvailable}
                  onChange={(e) => setIsAvailable(e.target.checked)}
                  className="sr-only peer"
                />
                <div className="w-11 h-6 bg-dairy-subtle peer-focus:outline-none rounded-full peer peer-checked:after:translate-x-full peer-checked:after:border-white after:content-[''] after:absolute after:top-[2px] after:left-[2px] after:bg-white after:border-dairy-subtle after:border after:rounded-full after:h-5 after:w-5 after:transition-all peer-checked:bg-emerald-600" />
              </label>
            </div>

            <div className="p-3.5 rounded-xl bg-dairy-surface-low border border-dairy-subtle flex items-center justify-between">
              <div>
                <p className="font-bold text-xs text-dairy-dark">
                  Product Lifecycle Status
                </p>
                <p className="text-[11px] text-muted-foreground">
                  {isActive
                    ? "Active in Daily Farm Harvest"
                    : "Inactive / Archived SKU"}
                </p>
              </div>
              <label className="relative inline-flex items-center cursor-pointer">
                <input
                  type="checkbox"
                  disabled={isSubmitting}
                  checked={isActive}
                  onChange={(e) => setIsActive(e.target.checked)}
                  className="sr-only peer"
                />
                <div className="w-11 h-6 bg-dairy-subtle peer-focus:outline-none rounded-full peer peer-checked:after:translate-x-full peer-checked:after:border-white after:content-[''] after:absolute after:top-[2px] after:left-[2px] after:bg-white after:border-dairy-subtle after:border after:rounded-full after:h-5 after:w-5 after:transition-all peer-checked:bg-primary" />
              </label>
            </div>
          </div>

          <div className="p-3 rounded-xl bg-primary/5 border border-primary/20 text-xs text-dairy-dark flex items-start gap-2">
            <Info className="h-4 w-4 text-primary shrink-0 mt-0.5" />
            <p className="text-[11px] text-muted-foreground leading-snug">
              <strong>Order Snapshot Protection:</strong> Modifying pricing or
              specifications here updates future catalog displays only.
              Historical order-item snapshots and previous non-GST bills remain
              immutable.
            </p>
          </div>

          {/* Drawer Actions Footer */}
          <div className="pt-3 border-t border-dairy-subtle flex items-center justify-between sticky bottom-0 bg-white py-2">
            <button
              type="button"
              disabled={isSubmitting || isUploading}
              onClick={onClose}
              className="px-4 py-2 rounded-xl border border-dairy-subtle text-xs font-semibold text-dairy-dark hover:bg-dairy-surface-low disabled:opacity-50"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={isSubmitting || isUploading}
              className="px-6 py-2.5 rounded-xl bg-primary hover:bg-primary-container text-white text-xs font-bold shadow-md transition-all flex items-center gap-1.5 disabled:opacity-50"
            >
              <CheckCircle2 className="h-4 w-4" />
              <span>
                {isSubmitting
                  ? "Saving..."
                  : isEdit
                  ? "Save & Publish Changes"
                  : "Create & Publish Product"}
              </span>
            </button>
          </div>
        </form>
      </aside>
    </div>
  );
}
