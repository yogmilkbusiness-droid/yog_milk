"use client";

import { useState, useEffect } from "react";
import {
  X,
  CheckCircle2,
  Lock,
  ShieldCheck,
  QrCode,
  Building2,
  Truck,
  AlertCircle,
  Loader2,
} from "lucide-react";
import { RecordCashPaymentParams } from "@/lib/contracts/payment";
import { LivePaymentRecord } from "@/lib/repositories/payments-repository";
import { cn } from "@/lib/utils";

interface RecordPaymentModalProps {
  payment: LivePaymentRecord | null;
  pendingPayments?: LivePaymentRecord[];
  adminId: string;
  adminName: string;
  isOpen: boolean;
  onClose: () => void;
  onRecordPayment: (params: RecordCashPaymentParams) => Promise<void>;
}

export function RecordPaymentModal({
  payment,
  pendingPayments = [],
  adminId,
  adminName,
  isOpen,
  onClose,
  onRecordPayment,
}: RecordPaymentModalProps) {
  const [selectedPayment, setSelectedPayment] =
    useState<LivePaymentRecord | null>(payment);
  const [paymentMethod, setPaymentMethod] = useState<
    "COD" | "UPI" | "BANK_TRANSFER"
  >("COD");
  const [amount, setAmount] = useState<string>("0");
  const [receiptNumber, setReceiptNumber] = useState("");
  const [notes, setNotes] = useState("");
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  useEffect(() => {
    const target = payment || pendingPayments[0] || null;
    setSelectedPayment(target);
    setErrorMsg(null);
    if (target) {
      const defaultAmt =
        target.remainingBalance > 0 ? target.remainingBalance : target.amount;
      setAmount(defaultAmt.toFixed(2));
      setReceiptNumber("");
      setNotes("");
    }
  }, [payment, pendingPayments, isOpen]);

  if (!isOpen || !selectedPayment) return null;

  const maxCollectible =
    selectedPayment.remainingBalance > 0
      ? selectedPayment.remainingBalance
      : selectedPayment.amount;

  const handleSelectOrder = (orderId: string) => {
    const found = pendingPayments.find((p) => p.orderId === orderId);
    if (found) {
      setSelectedPayment(found);
      const amt =
        found.remainingBalance > 0 ? found.remainingBalance : found.amount;
      setAmount(amt.toFixed(2));
      setErrorMsg(null);
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (isSubmitting) return;

    const numericAmount = parseFloat(amount);
    if (!Number.isFinite(numericAmount) || numericAmount <= 0) {
      setErrorMsg("Please enter a valid collected amount greater than ₹0.00.");
      return;
    }
    if (numericAmount > maxCollectible + 0.001) {
      setErrorMsg(
        `Collected amount cannot exceed remaining balance (₹${maxCollectible.toFixed(2)}).`
      );
      return;
    }
    if (!receiptNumber.trim()) {
      setErrorMsg("Physical receipt / vault slip number is required.");
      return;
    }

    setErrorMsg(null);
    setIsSubmitting(true);
    try {
      await onRecordPayment({
        orderId: selectedPayment.orderId,
        amountCollected: Math.round(numericAmount * 100) / 100,
        paymentMethod,
        adminId,
        adminName,
        receiptNumber: receiptNumber.trim(),
        notes: notes.trim() || undefined,
      });
      onClose();
    } catch (err) {
      setErrorMsg(
        err instanceof Error ? err.message : "Failed to record payment."
      );
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-primary/50 backdrop-blur-xs animate-in fade-in">
      <div className="w-full max-w-xl bg-white rounded-2xl border border-dairy-subtle shadow-2xl flex flex-col max-h-[92vh] overflow-hidden">
        {/* Header */}
        <div className="px-6 py-4 border-b border-dairy-subtle flex items-center justify-between bg-dairy-surface-low shrink-0">
          <div className="flex items-center gap-2.5">
            <div className="w-8 h-8 rounded-lg bg-white border border-dairy-subtle flex items-center justify-center text-primary shadow-2xs">
              <ShieldCheck className="h-5 w-5 text-emerald-700" />
            </div>
            <div>
              <h3 className="font-serif text-lg font-bold text-primary">
                Record Offline / Cash Payment
              </h3>
              <p className="text-[11px] text-muted-foreground">
                Order Reference:{" "}
                <span className="font-mono text-primary font-bold">
                  {selectedPayment.orderCode}
                </span>{" "}
                · {selectedPayment.id}
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={onClose}
            disabled={isSubmitting}
            className="p-1.5 rounded-lg text-muted-foreground hover:text-dairy-dark hover:bg-dairy-surface transition-colors disabled:opacity-50"
          >
            <X className="h-5 w-5" />
          </button>
        </div>

        {/* Form Body */}
        <form
          onSubmit={handleSubmit}
          className="p-6 overflow-y-auto space-y-4 text-xs"
        >
          {errorMsg && (
            <div className="p-3 rounded-xl border border-red-200 bg-red-50 text-red-800 flex items-start gap-2">
              <AlertCircle className="h-4 w-4 shrink-0 mt-0.5 text-red-600" />
              <span>{errorMsg}</span>
            </div>
          )}

          {!payment && pendingPayments.length > 1 && (
            <div>
              <label className="block font-bold text-dairy-dark mb-1">
                Select Pending Order
              </label>
              <select
                value={selectedPayment.orderId}
                onChange={(e) => handleSelectOrder(e.target.value)}
                className="w-full px-3 py-2 rounded-xl border border-dairy-subtle bg-dairy-surface-low/50 text-xs text-dairy-dark focus:outline-none focus:ring-1 focus:ring-primary"
              >
                {pendingPayments.map((p) => (
                  <option key={p.paymentUuid} value={p.orderId}>
                    {p.orderCode} · {p.retailerBusinessName} (Due ₹
                    {p.remainingBalance.toFixed(2)})
                  </option>
                ))}
              </select>
            </div>
          )}

          {/* Order / Customer Summary Banner */}
          <div className="p-4 rounded-xl bg-dairy-surface-low border border-dairy-subtle space-y-3">
            <div className="flex items-start justify-between border-b border-dairy-subtle/80 pb-2.5">
              <div>
                <p className="text-[10px] uppercase font-bold text-muted-foreground">
                  CUSTOMER ACCOUNT
                </p>
                <p className="text-sm font-bold text-primary">
                  {selectedPayment.retailerBusinessName}
                </p>
                <p className="text-[11px] text-muted-foreground">
                  {selectedPayment.retailerOwnerName || "Owner"} ·{" "}
                  {selectedPayment.retailerArea}
                </p>
              </div>
              <div className="text-right">
                {selectedPayment.hasPendingPaymentBlock && (
                  <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full bg-red-100 text-red-800 text-[10px] font-bold">
                    <Lock className="h-3 w-3" />
                    Payment Pending Block Active
                  </span>
                )}
                <p className="text-[10px] text-muted-foreground mt-1 font-mono">
                  Non-GST Agricultural Produce
                </p>
              </div>
            </div>

            <div className="grid grid-cols-3 gap-2.5 pt-1">
              <div className="bg-white p-2.5 rounded-lg border border-dairy-subtle">
                <span className="text-[10px] text-muted-foreground uppercase block font-semibold">
                  Order Total
                </span>
                <span className="text-sm font-mono font-bold text-dairy-dark">
                  ₹{selectedPayment.orderTotal.toFixed(2)}
                </span>
              </div>
              <div className="bg-white p-2.5 rounded-lg border border-dairy-subtle">
                <span className="text-[10px] text-muted-foreground uppercase block font-semibold">
                  Already Paid
                </span>
                <span className="text-sm font-mono font-bold text-emerald-700">
                  ₹{selectedPayment.amountReceived.toFixed(2)}
                </span>
              </div>
              <div className="bg-amber-50/70 p-2.5 rounded-lg border border-amber-200">
                <span className="text-[10px] text-amber-900 uppercase block font-semibold">
                  Remaining Due
                </span>
                <span className="text-sm font-mono font-bold text-primary">
                  ₹{maxCollectible.toFixed(2)}
                </span>
              </div>
            </div>
          </div>

          {/* Payment Amount Input */}
          <div className="space-y-1.5">
            <div className="flex items-center justify-between">
              <label className="font-bold text-dairy-dark">
                Payment Amount Received (₹){" "}
                <span className="text-red-500">*</span>
              </label>
              <span className="px-2 py-0.5 rounded bg-primary/10 text-primary text-[10px] font-bold font-mono">
                {parseFloat(amount || "0") >= maxCollectible
                  ? "Full Settlement"
                  : "Partial Collection"}
              </span>
            </div>
            <div className="relative">
              <span className="absolute left-3.5 top-1/2 -translate-y-1/2 font-bold text-primary text-sm">
                ₹
              </span>
              <input
                type="number"
                step="0.01"
                min="0.01"
                max={maxCollectible}
                value={amount}
                onChange={(e) => setAmount(e.target.value)}
                className="w-full pl-8 pr-4 py-2 rounded-xl border border-dairy-subtle bg-dairy-surface-low/50 text-dairy-dark font-mono text-sm font-bold focus:outline-none focus:ring-1 focus:ring-primary"
                required
              />
            </div>
            <p className="text-[11px] text-muted-foreground">
              Full settlement immediately releases Rule 4.4 checkout ordering
              restrictions.
            </p>
          </div>

          {/* Payment Method Selector */}
          <div>
            <label className="block font-bold text-dairy-dark mb-1.5">
              Payment Channel &amp; Receipt Mode
            </label>
            <div className="grid grid-cols-3 gap-2">
              <button
                type="button"
                onClick={() => setPaymentMethod("COD")}
                className={cn(
                  "p-3 rounded-xl border flex flex-col items-center justify-center text-center transition-all",
                  paymentMethod === "COD"
                    ? "border-primary bg-primary/10 font-bold text-primary shadow-2xs"
                    : "border-dairy-subtle hover:bg-dairy-surface-low text-muted-foreground"
                )}
              >
                <Truck className="h-5 w-5 mb-1 text-primary" />
                <span className="text-xs">Cash on Delivery</span>
                <span className="text-[9px] text-muted-foreground mt-0.5">
                  (Physical Vault Handover)
                </span>
              </button>

              <button
                type="button"
                onClick={() => setPaymentMethod("UPI")}
                className={cn(
                  "p-3 rounded-xl border flex flex-col items-center justify-center text-center transition-all",
                  paymentMethod === "UPI"
                    ? "border-primary bg-primary/10 font-bold text-primary shadow-2xs"
                    : "border-dairy-subtle hover:bg-dairy-surface-low text-muted-foreground"
                )}
              >
                <QrCode className="h-5 w-5 mb-1 text-secondary" />
                <span className="text-xs">Direct UPI / QR</span>
                <span className="text-[9px] text-muted-foreground mt-0.5">
                  (Depot Terminal)
                </span>
              </button>

              <button
                type="button"
                onClick={() => setPaymentMethod("BANK_TRANSFER")}
                className={cn(
                  "p-3 rounded-xl border flex flex-col items-center justify-center text-center transition-all",
                  paymentMethod === "BANK_TRANSFER"
                    ? "border-primary bg-primary/10 font-bold text-primary shadow-2xs"
                    : "border-dairy-subtle hover:bg-dairy-surface-low text-muted-foreground"
                )}
              >
                <Building2 className="h-5 w-5 mb-1 text-indigo-700" />
                <span className="text-xs">Bank Transfer</span>
                <span className="text-[9px] text-muted-foreground mt-0.5">
                  (NEFT / RTGS)
                </span>
              </button>
            </div>
          </div>

          {/* Double Column: Receipt No & Receiver */}
          <div className="grid grid-cols-2 gap-3">
            <div>
              <label className="block font-bold text-dairy-dark mb-1">
                Physical Receipt / Vault Slip #{" "}
                <span className="text-red-500">*</span>
              </label>
              <input
                type="text"
                required
                value={receiptNumber}
                onChange={(e) => setReceiptNumber(e.target.value)}
                placeholder="e.g. VAULT-2026-0891"
                className="w-full px-3 py-2 rounded-xl border border-dairy-subtle bg-white text-xs font-mono text-dairy-dark focus:outline-none focus:ring-1 focus:ring-primary"
              />
            </div>
            <div>
              <label className="block font-bold text-dairy-dark mb-1">
                Authorized Receiver
              </label>
              <input
                type="text"
                readOnly
                value={adminName}
                className="w-full px-3 py-2 rounded-xl border border-dairy-subtle bg-dairy-surface-low/50 text-xs text-muted-foreground focus:outline-none"
              />
            </div>
          </div>

          {/* Admin Notes */}
          <div>
            <label className="block font-bold text-dairy-dark mb-1">
              Administrative Audit Note
            </label>
            <textarea
              value={notes}
              onChange={(e) => setNotes(e.target.value)}
              placeholder="Record driver handoff note, bank reference, or cash verification details..."
              rows={2}
              className="w-full p-2.5 rounded-xl border border-dairy-subtle bg-white text-xs text-dairy-dark focus:outline-none focus:ring-1 focus:ring-primary"
            />
          </div>

          {/* Footer Actions */}
          <div className="pt-3 border-t border-dairy-subtle flex items-center justify-between">
            <button
              type="button"
              onClick={onClose}
              disabled={isSubmitting}
              className="px-4 py-2 rounded-xl border border-dairy-subtle text-dairy-dark hover:bg-dairy-surface disabled:opacity-50"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={isSubmitting}
              className="px-5 py-2.5 rounded-xl bg-primary hover:bg-primary-container text-white font-bold shadow-md transition-all flex items-center gap-1.5 disabled:opacity-60"
            >
              {isSubmitting ? (
                <Loader2 className="h-4 w-4 animate-spin" />
              ) : (
                <CheckCircle2 className="h-4 w-4" />
              )}
              <span>
                {isSubmitting
                  ? "Recording..."
                  : "Confirm Payment & Release Block"}
              </span>
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
