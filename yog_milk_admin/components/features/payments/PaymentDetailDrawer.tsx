"use client";

import {
  X,
  CheckCircle2,
  Clock,
  Receipt,
  History,
  Lock,
  Loader2,
  AlertCircle,
} from "lucide-react";
import { PaymentDetailResult } from "@/lib/repositories/payments-repository";
import { cn } from "@/lib/utils";

interface PaymentDetailDrawerProps {
  detail: PaymentDetailResult | null;
  isOpen: boolean;
  isLoading: boolean;
  error: string | null;
  canRecordPayments: boolean;
  onClose: () => void;
  onRecordPaymentClick: () => void;
}

export function PaymentDetailDrawer({
  detail,
  isOpen,
  isLoading,
  error,
  canRecordPayments,
  onClose,
  onRecordPaymentClick,
}: PaymentDetailDrawerProps) {
  if (!isOpen) return null;

  const payment = detail?.payment;
  const transactions = detail?.transactions ?? [];
  const canCollect =
    canRecordPayments &&
    payment &&
    payment.remainingBalance > 0 &&
    payment.orderStatus !== "CANCELLED";

  return (
    <div className="fixed inset-0 z-50 flex justify-end bg-primary/40 backdrop-blur-xs animate-in fade-in">
      <div className="w-full max-w-lg bg-white h-full shadow-2xl border-l border-dairy-subtle flex flex-col">
        {/* Header */}
        <div className="px-6 py-4 border-b border-dairy-subtle bg-dairy-surface-low flex items-center justify-between shrink-0">
          <div>
            <h3 className="font-serif text-lg font-bold text-primary">
              Payment Ledger Inspection
            </h3>
            <p className="text-[11px] text-muted-foreground font-mono">
              {payment ? `${payment.id} · Order ${payment.orderCode}` : "Loading record..."}
            </p>
          </div>
          <button
            type="button"
            onClick={onClose}
            className="p-1.5 rounded-lg text-muted-foreground hover:text-dairy-dark hover:bg-dairy-surface transition-colors"
          >
            <X className="h-5 w-5" />
          </button>
        </div>

        {/* Body */}
        <div className="flex-1 overflow-y-auto p-6 space-y-5 text-xs">
          {isLoading ? (
            <div className="flex flex-col items-center justify-center py-16 text-muted-foreground gap-2">
              <Loader2 className="h-6 w-6 animate-spin text-primary" />
              <span>Loading payment &amp; transaction ledger...</span>
            </div>
          ) : error ? (
            <div className="p-4 rounded-xl border border-red-200 bg-red-50 text-red-800 flex items-start gap-2">
              <AlertCircle className="h-4 w-4 shrink-0 mt-0.5" />
              <span>{error}</span>
            </div>
          ) : payment ? (
            <>
              {/* Shop & Status Card */}
              <div className="p-4 rounded-xl bg-dairy-surface-low border border-dairy-subtle space-y-2">
                <div className="flex items-start justify-between gap-2">
                  <div>
                    <p className="text-sm font-bold text-primary">
                      {payment.retailerBusinessName}
                    </p>
                    <p className="text-[11px] text-muted-foreground">
                      {payment.retailerOwnerName || "Owner"} ·{" "}
                      {payment.retailerArea}
                      {payment.retailerPhone ? ` · ${payment.retailerPhone}` : ""}
                    </p>
                  </div>
                  <span
                    className={cn(
                      "inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[10px] font-bold",
                      payment.paymentStatus === "PAID" &&
                        "bg-emerald-100 text-emerald-800",
                      payment.paymentStatus === "PENDING" &&
                        "bg-amber-100 text-amber-800",
                      payment.paymentStatus === "PARTIALLY_PAID" &&
                        "bg-orange-100 text-orange-800",
                      payment.paymentStatus === "PROCESSING" &&
                        "bg-blue-100 text-blue-800",
                      payment.paymentStatus === "REFUNDED" &&
                        "bg-zinc-100 text-zinc-700",
                      payment.paymentStatus === "FAILED" &&
                        "bg-red-100 text-red-800"
                    )}
                  >
                    ● {payment.paymentStatus}
                  </span>
                </div>
                {payment.hasPendingPaymentBlock && (
                  <div className="pt-2 border-t border-dairy-subtle/70 flex items-center gap-1.5 text-[11px] text-red-700 font-semibold">
                    <Lock className="h-3.5 w-3.5" />
                    <span>
                      Rule 4.4 ordering block currently active on this retailer
                    </span>
                  </div>
                )}
              </div>

              {/* Financial Breakdown */}
              <div className="grid grid-cols-3 gap-3">
                <div className="p-3 rounded-xl border border-dairy-subtle bg-white">
                  <span className="text-[10px] text-muted-foreground uppercase font-bold block">
                    Order Total
                  </span>
                  <span className="text-base font-mono font-bold text-dairy-dark">
                    ₹{payment.orderTotal.toFixed(2)}
                  </span>
                </div>
                <div className="p-3 rounded-xl border border-dairy-subtle bg-emerald-50/40">
                  <span className="text-[10px] text-emerald-800 uppercase font-bold block">
                    Total Paid
                  </span>
                  <span className="text-base font-mono font-bold text-emerald-800">
                    ₹{payment.amountReceived.toFixed(2)}
                  </span>
                </div>
                <div className="p-3 rounded-xl border border-amber-200 bg-amber-50/60">
                  <span className="text-[10px] text-amber-900 uppercase font-bold block">
                    Remaining Due
                  </span>
                  <span className="text-base font-mono font-bold text-primary">
                    ₹{payment.remainingBalance.toFixed(2)}
                  </span>
                </div>
              </div>

              {/* Metadata */}
              <div className="p-4 rounded-xl border border-dairy-subtle bg-white space-y-2">
                <div className="flex justify-between">
                  <span className="text-muted-foreground">Payment Method</span>
                  <span className="font-semibold text-dairy-dark">
                    {payment.paymentMethod}
                  </span>
                </div>
                <div className="flex justify-between">
                  <span className="text-muted-foreground">Order Status</span>
                  <span className="font-mono font-semibold text-dairy-dark">
                    {payment.orderStatus}
                  </span>
                </div>
                {payment.receiptNumber && (
                  <div className="flex justify-between">
                    <span className="text-muted-foreground">Latest Receipt #</span>
                    <span className="font-mono font-bold text-emerald-800">
                      {payment.receiptNumber}
                    </span>
                  </div>
                )}
                {payment.transactionReference && (
                  <div className="flex justify-between">
                    <span className="text-muted-foreground">Gateway Ref</span>
                    <span className="font-mono text-dairy-dark">
                      {payment.transactionReference}
                    </span>
                  </div>
                )}
                {payment.recordedByAdminName && (
                  <div className="flex justify-between">
                    <span className="text-muted-foreground">Recorded By</span>
                    <span className="font-semibold text-dairy-dark">
                      {payment.recordedByAdminName}
                    </span>
                  </div>
                )}
                <div className="flex justify-between">
                  <span className="text-muted-foreground">Last Updated</span>
                  <span className="text-dairy-dark">{payment.recordedAt}</span>
                </div>
              </div>

              {/* Immutable Transaction Ledger */}
              <div className="space-y-2.5">
                <div className="flex items-center gap-2 font-bold text-dairy-dark">
                  <History className="h-4 w-4 text-primary" />
                  <span>
                    Immutable Transaction Ledger ({transactions.length})
                  </span>
                </div>

                {transactions.length === 0 ? (
                  <div className="p-4 rounded-xl border border-dashed border-dairy-subtle text-center text-muted-foreground">
                    <Clock className="h-5 w-5 mx-auto mb-1 opacity-50" />
                    <p>No collections or refunds recorded yet.</p>
                  </div>
                ) : (
                  <div className="space-y-2">
                    {transactions.map((tx) => (
                      <div
                        key={tx.id}
                        className="p-3.5 rounded-xl border border-dairy-subtle bg-dairy-surface-low/40 space-y-1.5"
                      >
                        <div className="flex items-center justify-between">
                          <span
                            className={cn(
                              "px-2 py-0.5 rounded text-[10px] font-bold font-mono",
                              tx.txType === "REFUND"
                                ? "bg-red-100 text-red-800"
                                : "bg-emerald-100 text-emerald-800"
                            )}
                          >
                            {tx.txType} · {tx.paymentMethod}
                          </span>
                          <span className="font-mono font-bold text-sm text-primary">
                            {tx.txType === "REFUND" ? "-" : "+"}₹
                            {tx.amount.toFixed(2)}
                          </span>
                        </div>
                        <div className="flex items-center justify-between text-[11px] text-muted-foreground">
                          <span className="flex items-center gap-1 font-mono text-dairy-dark">
                            <Receipt className="h-3 w-3 text-muted-foreground" />
                            {tx.receiptNumber || tx.providerPaymentId || "—"}
                          </span>
                          <span>{tx.createdAt}</span>
                        </div>
                        {tx.recordedByAdminName && (
                          <p className="text-[11px] text-muted-foreground">
                            Recorded by{" "}
                            <strong className="text-dairy-dark">
                              {tx.recordedByAdminName}
                            </strong>
                          </p>
                        )}
                        {tx.notes && (
                          <p className="text-[11px] text-dairy-dark bg-white px-2.5 py-1.5 rounded-lg border border-dairy-subtle/70">
                            {tx.notes}
                          </p>
                        )}
                      </div>
                    ))}
                  </div>
                )}
              </div>
            </>
          ) : null}
        </div>

        {/* Footer */}
        <div className="px-6 py-4 border-t border-dairy-subtle bg-white flex items-center justify-between shrink-0">
          <button
            type="button"
            onClick={onClose}
            className="px-4 py-2 rounded-xl border border-dairy-subtle text-xs font-semibold text-dairy-dark hover:bg-dairy-surface-low"
          >
            Close
          </button>
          {canCollect && (
            <button
              type="button"
              onClick={onRecordPaymentClick}
              className="px-4 py-2 rounded-xl bg-primary hover:bg-primary-container text-white text-xs font-bold flex items-center gap-1.5 shadow-sm"
            >
              <CheckCircle2 className="h-4 w-4" />
              <span>Record Collection</span>
            </button>
          )}
        </div>
      </div>
    </div>
  );
}
