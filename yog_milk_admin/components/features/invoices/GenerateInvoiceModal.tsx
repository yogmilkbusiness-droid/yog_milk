"use client";

import { useState, useEffect } from "react";
import { X, FilePlus2, Loader2, AlertCircle, CheckCircle2 } from "lucide-react";
import { EligibleOrderForInvoice } from "@/lib/repositories/invoices-repository";

interface GenerateInvoiceModalProps {
  isOpen: boolean;
  eligibleOrders: EligibleOrderForInvoice[];
  isLoadingOrders: boolean;
  onClose: () => void;
  onGenerate: (orderId: string) => Promise<void>;
}

export function GenerateInvoiceModal({
  isOpen,
  eligibleOrders,
  isLoadingOrders,
  onClose,
  onGenerate,
}: GenerateInvoiceModalProps) {
  const [selectedOrderId, setSelectedOrderId] = useState("");
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  useEffect(() => {
    setErrorMsg(null);
    if (eligibleOrders.length > 0) {
      setSelectedOrderId(eligibleOrders[0].orderId);
    } else {
      setSelectedOrderId("");
    }
  }, [eligibleOrders, isOpen]);

  if (!isOpen) return null;

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedOrderId || isSubmitting) return;
    setErrorMsg(null);
    setIsSubmitting(true);
    try {
      await onGenerate(selectedOrderId);
      onClose();
    } catch (err) {
      setErrorMsg(
        err instanceof Error ? err.message : "Failed to generate invoice."
      );
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-primary/50 backdrop-blur-xs animate-in fade-in">
      <div className="w-full max-w-lg bg-white rounded-2xl border border-dairy-subtle shadow-2xl overflow-hidden">
        <div className="px-6 py-4 border-b border-dairy-subtle bg-dairy-surface-low flex items-center justify-between">
          <div className="flex items-center gap-2.5">
            <FilePlus2 className="h-5 w-5 text-primary" />
            <div>
              <h3 className="font-serif text-lg font-bold text-primary">
                Generate Non-GST Invoice
              </h3>
              <p className="text-[11px] text-muted-foreground">
                Allocate an invoice number from historical order snapshots.
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={onClose}
            disabled={isSubmitting}
            className="p-1.5 rounded-lg text-muted-foreground hover:text-dairy-dark hover:bg-dairy-surface"
          >
            <X className="h-5 w-5" />
          </button>
        </div>

        <form onSubmit={handleSubmit} className="p-6 space-y-4 text-xs">
          {errorMsg && (
            <div className="p-3 rounded-xl border border-red-200 bg-red-50 text-red-800 flex items-start gap-2">
              <AlertCircle className="h-4 w-4 shrink-0 mt-0.5 text-red-600" />
              <span>{errorMsg}</span>
            </div>
          )}

          {isLoadingOrders ? (
            <div className="py-8 flex flex-col items-center justify-center gap-2 text-muted-foreground">
              <Loader2 className="h-5 w-5 animate-spin text-primary" />
              <span>Checking eligible orders without invoices...</span>
            </div>
          ) : eligibleOrders.length === 0 ? (
            <div className="p-4 rounded-xl bg-emerald-50/70 border border-emerald-200 text-emerald-900 flex items-start gap-2.5">
              <CheckCircle2 className="h-4 w-4 shrink-0 mt-0.5 text-emerald-700" />
              <div>
                <p className="font-bold">All eligible orders are invoiced</p>
                <p className="mt-0.5 text-[11px]">
                  Every active non-cancelled order already has an issued commercial invoice.
                </p>
              </div>
            </div>
          ) : (
            <div>
              <label className="block font-bold text-dairy-dark mb-1.5">
                Select Eligible Order
              </label>
              <select
                value={selectedOrderId}
                onChange={(e) => setSelectedOrderId(e.target.value)}
                className="w-full px-3 py-2 rounded-xl border border-dairy-subtle bg-dairy-surface-low/50 text-xs text-dairy-dark focus:outline-none focus:ring-1 focus:ring-primary"
                required
              >
                {eligibleOrders.map((o) => (
                  <option key={o.orderId} value={o.orderId}>
                    {o.orderCode} · {o.retailerBusinessName} ({o.orderStatus}) — ₹
                    {o.totalPayable.toFixed(2)}
                  </option>
                ))}
              </select>
              <p className="mt-1.5 text-[11px] text-muted-foreground">
                Pricing and line items are copied strictly from historical order snapshots.
              </p>
            </div>
          )}

          <div className="pt-3 border-t border-dairy-subtle flex items-center justify-end gap-2.5">
            <button
              type="button"
              onClick={onClose}
              disabled={isSubmitting}
              className="px-4 py-2 rounded-xl border border-dairy-subtle text-dairy-dark hover:bg-dairy-surface"
            >
              Close
            </button>
            {eligibleOrders.length > 0 && (
              <button
                type="submit"
                disabled={isSubmitting || !selectedOrderId}
                className="px-5 py-2 rounded-xl bg-primary hover:bg-primary-container text-white font-bold flex items-center gap-1.5 disabled:opacity-60"
              >
                {isSubmitting ? (
                  <Loader2 className="h-4 w-4 animate-spin" />
                ) : (
                  <FilePlus2 className="h-4 w-4" />
                )}
                <span>{isSubmitting ? "Generating..." : "Generate Invoice & PDF"}</span>
              </button>
            )}
          </div>
        </form>
      </div>
    </div>
  );
}
