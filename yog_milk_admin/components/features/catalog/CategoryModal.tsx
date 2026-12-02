"use client";

import { useState } from "react";
import {
  X,
  PlusCircle,
  Edit2,
  Trash2,
  Eye,
  EyeOff,
  FolderTree,
  AlertCircle,
} from "lucide-react";
import { ProductCategory } from "@/lib/contracts/product";
import { cn } from "@/lib/utils";

interface CategoryModalProps {
  categories: ProductCategory[];
  isOpen: boolean;
  onClose: () => void;
  onCreateCategory: (name: string, description: string) => void | Promise<void>;
  onUpdateCategory: (
    id: string,
    updates: Partial<ProductCategory>
  ) => void | Promise<void>;
  onDeleteCategory: (id: string) => void | Promise<void>;
}

export function CategoryModal({
  categories,
  isOpen,
  onClose,
  onCreateCategory,
  onUpdateCategory,
  onDeleteCategory,
}: CategoryModalProps) {
  const [isAddingNew, setIsAddingNew] = useState(false);
  const [editingCatId, setEditingCatId] = useState<string | null>(null);

  const [newName, setNewName] = useState("");
  const [newDesc, setNewDesc] = useState("");

  const [editName, setEditName] = useState("");
  const [editDesc, setEditDesc] = useState("");

  const [isSubmitting, setIsSubmitting] = useState(false);
  const [localError, setLocalError] = useState<string | null>(null);

  if (!isOpen) return null;

  const handleCreate = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!newName.trim() || isSubmitting) return;
    setLocalError(null);
    setIsSubmitting(true);
    try {
      await onCreateCategory(newName.trim(), newDesc.trim());
      setNewName("");
      setNewDesc("");
      setIsAddingNew(false);
    } catch (err) {
      setLocalError(
        err instanceof Error ? err.message : "Failed to create category."
      );
    } finally {
      setIsSubmitting(false);
    }
  };

  const startEdit = (cat: ProductCategory) => {
    setLocalError(null);
    setEditingCatId(cat.id);
    setEditName(cat.name);
    setEditDesc(cat.description || "");
  };

  const handleSaveEdit = async (id: string) => {
    if (!editName.trim() || isSubmitting) return;
    setLocalError(null);
    setIsSubmitting(true);
    try {
      await onUpdateCategory(id, {
        name: editName.trim(),
        description: editDesc.trim(),
      });
      setEditingCatId(null);
    } catch (err) {
      setLocalError(
        err instanceof Error ? err.message : "Failed to update category."
      );
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleToggleVisible = async (cat: ProductCategory) => {
    if (isSubmitting) return;
    setLocalError(null);
    setIsSubmitting(true);
    try {
      await onUpdateCategory(cat.id, { isVisible: !cat.isVisible });
    } catch (err) {
      setLocalError(
        err instanceof Error ? err.message : "Failed to update visibility."
      );
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleDelete = async (id: string) => {
    if (isSubmitting) return;
    setLocalError(null);
    setIsSubmitting(true);
    try {
      await onDeleteCategory(id);
    } catch (err) {
      setLocalError(
        err instanceof Error ? err.message : "Failed to delete category."
      );
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-primary/40 backdrop-blur-xs">
      <div className="w-full max-w-xl bg-white rounded-2xl border border-dairy-subtle shadow-2xl overflow-hidden flex flex-col max-h-[85vh] animate-in fade-in zoom-in-95">
        {/* Header */}
        <div className="px-6 py-4 bg-dairy-surface-low border-b border-dairy-subtle flex items-center justify-between">
          <div className="flex items-center gap-2">
            <FolderTree className="h-5 w-5 text-primary" />
            <div>
              <h2 className="font-serif text-base font-bold text-primary">
                Storefront Category Management
              </h2>
              <p className="text-xs text-muted-foreground mt-0.5">
                Organize product segments displayed in retailer app catalog tabs
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={onClose}
            disabled={isSubmitting}
            className="p-1.5 rounded-lg text-muted-foreground hover:text-dairy-dark disabled:opacity-50"
          >
            <X className="h-5 w-5" />
          </button>
        </div>

        {/* Content Body */}
        <div className="p-6 overflow-y-auto space-y-4 flex-1">
          {localError && (
            <div className="p-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-800 text-xs flex items-start gap-2">
              <AlertCircle className="h-4 w-4 text-rose-600 shrink-0 mt-0.5" />
              <span>{localError}</span>
            </div>
          )}

          {/* Add New Category Action */}
          {!isAddingNew ? (
            <button
              type="button"
              disabled={isSubmitting}
              onClick={() => {
                setLocalError(null);
                setIsAddingNew(true);
              }}
              className="w-full py-2.5 px-4 rounded-xl border border-dashed border-primary/40 hover:border-primary text-primary hover:bg-primary/5 text-xs font-bold flex items-center justify-center gap-1.5 transition-all disabled:opacity-50"
            >
              <PlusCircle className="h-4 w-4" />
              <span>+ Create New Dairy Category</span>
            </button>
          ) : (
            <form
              onSubmit={handleCreate}
              className="p-4 bg-dairy-surface-low rounded-xl border border-dairy-subtle space-y-3"
            >
              <div className="flex items-center justify-between">
                <span className="font-bold text-xs text-primary">
                  New Category Details
                </span>
                <button
                  type="button"
                  disabled={isSubmitting}
                  onClick={() => setIsAddingNew(false)}
                  className="text-xs text-muted-foreground hover:text-dairy-dark"
                >
                  Cancel
                </button>
              </div>
              <input
                type="text"
                required
                disabled={isSubmitting}
                placeholder="Category Name (e.g. Traditional Sweets)"
                value={newName}
                onChange={(e) => setNewName(e.target.value)}
                className="w-full text-xs rounded-xl px-3 py-2 bg-white border border-dairy-subtle outline-none focus:border-primary"
              />
              <input
                type="text"
                disabled={isSubmitting}
                placeholder="Short description..."
                value={newDesc}
                onChange={(e) => setNewDesc(e.target.value)}
                className="w-full text-xs rounded-xl px-3 py-2 bg-white border border-dairy-subtle outline-none focus:border-primary"
              />
              <button
                type="submit"
                disabled={isSubmitting}
                className="px-4 py-1.5 bg-primary hover:bg-primary-container text-white rounded-lg text-xs font-bold disabled:opacity-50"
              >
                {isSubmitting ? "Saving..." : "Save Category"}
              </button>
            </form>
          )}

          {/* Categories List */}
          <div className="space-y-2">
            <span className="text-[10px] uppercase font-bold text-muted-foreground tracking-wider block">
              Active Storefront Categories ({categories.length})
            </span>

            {categories.map((cat, idx) => {
              const isEditing = editingCatId === cat.id;

              return (
                <div
                  key={cat.id}
                  className="p-3 rounded-xl border border-dairy-subtle bg-white hover:bg-dairy-surface-low/40 transition-colors flex items-center justify-between gap-3 text-xs"
                >
                  {isEditing ? (
                    <div className="flex-1 space-y-2">
                      <input
                        type="text"
                        disabled={isSubmitting}
                        value={editName}
                        onChange={(e) => setEditName(e.target.value)}
                        className="w-full text-xs font-bold px-2 py-1 rounded border border-dairy-subtle bg-white"
                      />
                      <input
                        type="text"
                        disabled={isSubmitting}
                        value={editDesc}
                        onChange={(e) => setEditDesc(e.target.value)}
                        className="w-full text-xs px-2 py-1 rounded border border-dairy-subtle bg-white"
                      />
                      <div className="flex gap-2">
                        <button
                          type="button"
                          disabled={isSubmitting}
                          onClick={() => void handleSaveEdit(cat.id)}
                          className="px-3 py-1 bg-primary text-white rounded text-[11px] font-bold disabled:opacity-50"
                        >
                          {isSubmitting ? "Saving..." : "Save"}
                        </button>
                        <button
                          type="button"
                          disabled={isSubmitting}
                          onClick={() => setEditingCatId(null)}
                          className="px-2 py-1 text-muted-foreground text-[11px]"
                        >
                          Cancel
                        </button>
                      </div>
                    </div>
                  ) : (
                    <>
                      <div className="flex-1 min-w-0">
                        <div className="flex items-center gap-2">
                          <span className="font-mono text-muted-foreground text-[10px] font-bold">
                            #{idx + 1}
                          </span>
                          <span className="font-bold text-dairy-dark truncate">
                            {cat.name}
                          </span>
                          <span className="text-[10px] bg-secondary/10 text-secondary font-bold px-1.5 py-0.2 rounded-full font-mono">
                            {cat.itemCount} SKUs
                          </span>
                        </div>
                        {cat.description && (
                          <p className="text-[11px] text-muted-foreground truncate mt-0.5">
                            {cat.description}
                          </p>
                        )}
                      </div>

                      {/* Controls */}
                      <div className="flex items-center gap-1.5 shrink-0">
                        <button
                          type="button"
                          disabled={isSubmitting}
                          onClick={() => void handleToggleVisible(cat)}
                          title={
                            cat.isVisible
                              ? "Storefront Visible"
                              : "Hidden from Retailers"
                          }
                          className={cn(
                            "p-1.5 rounded-lg transition-colors disabled:opacity-50",
                            cat.isVisible
                              ? "text-emerald-700 hover:bg-emerald-50"
                              : "text-muted-foreground hover:bg-dairy-surface-low"
                          )}
                        >
                          {cat.isVisible ? (
                            <Eye className="h-4 w-4" />
                          ) : (
                            <EyeOff className="h-4 w-4" />
                          )}
                        </button>

                        <button
                          type="button"
                          disabled={isSubmitting}
                          onClick={() => startEdit(cat)}
                          title="Edit Category Name"
                          className="p-1.5 rounded-lg text-primary hover:bg-dairy-surface-low disabled:opacity-50"
                        >
                          <Edit2 className="h-4 w-4" />
                        </button>

                        <button
                          type="button"
                          disabled={isSubmitting}
                          onClick={() => void handleDelete(cat.id)}
                          title="Delete Category"
                          className="p-1.5 rounded-lg text-rose-600 hover:bg-rose-50 disabled:opacity-50"
                        >
                          <Trash2 className="h-4 w-4" />
                        </button>
                      </div>
                    </>
                  )}
                </div>
              );
            })}
          </div>
        </div>

        {/* Footer */}
        <div className="px-6 py-3 bg-dairy-surface-low border-t border-dairy-subtle flex justify-end">
          <button
            type="button"
            disabled={isSubmitting}
            onClick={onClose}
            className="px-4 py-1.5 rounded-xl bg-white border border-dairy-subtle text-xs font-bold text-dairy-dark hover:bg-dairy-surface disabled:opacity-50"
          >
            Done
          </button>
        </div>
      </div>
    </div>
  );
}
