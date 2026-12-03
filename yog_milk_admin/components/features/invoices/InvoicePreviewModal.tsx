"use client";

import { useState } from "react";
import {
  X,
  Printer,
  Download,
  ShieldCheck,
  CheckCircle2,
  Loader2,
  FileCheck2,
  History,
  AlertCircle,
} from "lucide-react";
import { LiveCommercialInvoice } from "@/lib/repositories/invoices-repository";
import { PaymentTransactionEntry } from "@/lib/repositories/payments-repository";
import { generateCommercialInvoicePdf } from "@/lib/utils/invoice-pdf";
import { cn } from "@/lib/utils";

interface InvoicePreviewModalProps {
  invoice: LiveCommercialInvoice | null;
  transactions?: PaymentTransactionEntry[];
  adminName: string;
  canManageInvoices: boolean;
  isLoadingDetail?: boolean;
  isOpen: boolean;
  onClose: () => void;
  onArchivePdf?: (invoice: LiveCommercialInvoice) => Promise<void>;
  onOpenSignedPdf?: (invoice: LiveCommercialInvoice) => Promise<void>;
}

export function InvoicePreviewModal({
  invoice,
  transactions = [],
  adminName,
  canManageInvoices,
  isLoadingDetail = false,
  isOpen,
  onClose,
  onArchivePdf,
  onOpenSignedPdf,
}: InvoicePreviewModalProps) {
  const [isArchiving, setIsArchiving] = useState(false);
  const [isDownloadingSigned, setIsDownloadingSigned] = useState(false);
  const [actionError, setActionError] = useState<string | null>(null);

  if (!isOpen || !invoice) return null;

  const handleDownloadPdf = async () => {
    setActionError(null);
    if (invoice.pdfStoragePath && onOpenSignedPdf) {
      setIsDownloadingSigned(true);
      try {
        await onOpenSignedPdf(invoice);
        return;
      } catch (err) {
        setActionError(
          err instanceof Error
            ? err.message
            : "Signed URL download failed; generating local PDF instead."
        );
      } finally {
        setIsDownloadingSigned(false);
      }
    }

    const blob = generateCommercialInvoicePdf({
      ...invoice,
      invoiceStatus: invoice.invoiceStatus,
      returnMemo: invoice.returnMemo,
    });
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = `${invoice.invoiceNumber}.pdf`;
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
    URL.revokeObjectURL(url);
  };

  const handleArchivePdf = async () => {
    if (!onArchivePdf || isArchiving) return;
    setActionError(null);
    setIsArchiving(true);
    try {
      await onArchivePdf(invoice);
    } catch (err) {
      setActionError(
        err instanceof Error ? err.message : "Failed to archive PDF."
      );
    } finally {
      setIsArchiving(false);
    }
  };

  const handlePrint = () => {
    window.print();
  };

  const amountReceived = invoice.amountReceived ?? 0;
  const balanceDue =
    invoice.balanceDue ?? Math.max(0, invoice.totalPayable - amountReceived);

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-3 sm:p-4 bg-primary/50 backdrop-blur-xs animate-in fade-in">
      <div className="w-full max-w-4xl bg-white rounded-2xl border border-dairy-subtle shadow-2xl flex flex-col max-h-[94vh] overflow-hidden">
        {/* Header toolbar */}
        <div className="px-6 py-3.5 bg-dairy-surface-low border-b border-dairy-subtle flex flex-wrap items-center justify-between gap-2 shrink-0">
          <div className="flex items-center gap-2">
            <span
              className={cn(
                "w-2.5 h-2.5 rounded-full",
                invoice.invoiceStatus === "PAID"
                  ? "bg-emerald-600"
                  : invoice.invoiceStatus === "VOIDED"
                  ? "bg-red-600"
                  : "bg-amber-500"
              )}
            />
            <span className="font-bold text-xs text-dairy-dark">
              Commercial Invoice ({invoice.invoiceNumber})
            </span>
            <span className="text-[10px] text-muted-foreground font-mono">
              · Non-GST Commercial Invoice
            </span>
            {invoice.pdfStoragePath && (
              <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full bg-emerald-100 text-emerald-800 text-[10px] font-bold">
                <FileCheck2 className="h-3 w-3" />
                PDF Archived
              </span>
            )}
          </div>

          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={handlePrint}
              className="p-1.5 rounded-lg text-muted-foreground hover:text-dairy-dark hover:bg-dairy-surface transition-colors"
              title="Print Bill"
            >
              <Printer className="h-4 w-4" />
            </button>

            {canManageInvoices && onArchivePdf && (
              <button
                type="button"
                onClick={() => void handleArchivePdf()}
                disabled={isArchiving}
                className="flex items-center gap-1.5 px-3 py-1.5 rounded-xl border border-dairy-subtle bg-white text-dairy-dark text-xs font-semibold hover:bg-dairy-surface transition-all disabled:opacity-50"
              >
                {isArchiving ? (
                  <Loader2 className="h-3.5 w-3.5 animate-spin" />
                ) : (
                  <ShieldCheck className="h-3.5 w-3.5 text-emerald-700" />
                )}
                <span>
                  {invoice.pdfStoragePath ? "Re-archive PDF" : "Archive PDF"}
                </span>
              </button>
            )}

            <button
              type="button"
              onClick={() => void handleDownloadPdf()}
              disabled={isDownloadingSigned}
              className="flex items-center gap-1.5 px-3 py-1.5 rounded-xl bg-primary text-white text-xs font-bold shadow-2xs hover:bg-primary-container transition-all disabled:opacity-50"
            >
              {isDownloadingSigned ? (
                <Loader2 className="h-3.5 w-3.5 animate-spin" />
              ) : (
                <Download className="h-3.5 w-3.5" />
              )}
              <span>Download PDF</span>
            </button>

            <button
              type="button"
              onClick={onClose}
              className="p-1.5 rounded-lg text-muted-foreground hover:text-dairy-dark hover:bg-dairy-surface transition-colors"
            >
              <X className="h-5 w-5" />
            </button>
          </div>
        </div>

        {actionError && (
          <div className="px-6 py-2.5 bg-red-50 border-b border-red-200 text-xs text-red-800 flex items-center gap-2">
            <AlertCircle className="h-4 w-4 shrink-0 text-red-600" />
            <span>{actionError}</span>
          </div>
        )}

        {/* Scrollable Paper Canvas */}
        <div className="flex-1 overflow-y-auto p-6 bg-dairy-surface-low/60 space-y-5">
          {isLoadingDetail ? (
            <div className="max-w-2xl mx-auto bg-white rounded-2xl p-12 border border-dairy-subtle flex flex-col items-center justify-center gap-2 text-xs text-muted-foreground">
              <Loader2 className="h-6 w-6 animate-spin text-primary" />
              <span>Loading historical invoice &amp; payment records...</span>
            </div>
          ) : (
            <>
              <div className="max-w-2xl mx-auto bg-white rounded-2xl p-6 sm:p-8 shadow-sm border border-[#E7E2D6] relative space-y-5">
                {/* Stamp on Top Right */}
                <div className="absolute top-6 right-6 text-right">
                  <span className="inline-block px-2.5 py-1 rounded bg-secondary/10 border border-secondary/20 text-[10px] font-bold tracking-wider text-primary uppercase">
                    INVOICE · NON-GST
                  </span>
                  <div className="text-[10px] text-muted-foreground font-mono mt-0.5">
                    {invoice.version}
                  </div>
                </div>

                {/* Farm Identity & Header */}
                <div className="border-b border-[#E7E2D6] pb-4">
                  <div className="flex items-center gap-2 mb-1">
                    <span className="font-serif text-2xl font-bold tracking-tight text-primary">
                      {invoice.supplierLegalName || invoice.firmName}
                    </span>
                  </div>
                  <div className="text-xs italic font-serif text-muted-foreground mb-2">
                    &ldquo;{invoice.firmTagline}&rdquo;
                  </div>
                  {(invoice.firmAddress ||
                    invoice.supplierPhone ||
                    invoice.supplierEmail) && (
                    <div className="text-[11px] text-muted-foreground leading-relaxed">
                      {invoice.firmAddress && <div>{invoice.firmAddress}</div>}
                      {(invoice.supplierPhone || invoice.supplierEmail) && (
                        <div>
                          {[
                            invoice.supplierPhone
                              ? `Ph: ${invoice.supplierPhone}`
                              : "",
                            invoice.supplierEmail || "",
                          ]
                            .filter(Boolean)
                            .join(" · ")}
                        </div>
                      )}
                    </div>
                  )}

                  {/* Document Title (Strict Non-GST) */}
                  <div className="mt-4 pt-3 border-t border-dashed border-[#E7E2D6] flex items-center justify-between">
                    <div>
                      <h2 className="text-base font-bold text-primary">
                        Commercial Invoice / Delivery Memo
                      </h2>
                      <span className="text-xs font-mono font-bold text-secondary">
                        {invoice.invoiceNumber}
                      </span>
                      <span className="ml-1.5 text-[10px] bg-dairy-surface text-dairy-dark px-1.5 py-0.5 rounded font-mono font-semibold">
                        {invoice.invoiceStatus}
                      </span>
                    </div>
                    <div className="text-right text-xs">
                      <div className="text-muted-foreground">
                        Order Ref:{" "}
                        <span className="font-mono font-bold text-primary">
                          {invoice.orderCode}
                        </span>
                      </div>
                      <div className="text-muted-foreground">
                        Date:{" "}
                        <span className="text-dairy-dark">
                          {invoice.invoiceDate}
                        </span>
                      </div>
                    </div>
                  </div>
                </div>

                {/* Billed To Customer Card */}
                <div className="p-3.5 rounded-xl border border-[#E7E2D6] bg-dairy-surface-low/50 text-xs">
                  <div className="flex items-center justify-between mb-1">
                    <span className="text-[10px] text-muted-foreground uppercase font-bold tracking-wider">
                      Billed Retail Partner
                    </span>
                    <span
                      className={cn(
                        "px-2 py-0.5 rounded text-[10px] font-bold",
                        invoice.invoiceStatus === "PAID"
                          ? "bg-emerald-100 text-emerald-800"
                          : invoice.invoiceStatus === "VOIDED"
                          ? "bg-red-100 text-red-800"
                          : "bg-amber-100 text-amber-800"
                      )}
                    >
                      ● {invoice.invoiceStatus}
                    </span>
                  </div>
                  <div className="font-bold text-sm text-primary">
                    {invoice.retailerBusinessName}
                  </div>
                  {invoice.retailerOwnerName && (
                    <div className="text-dairy-dark font-medium">
                      Proprietor: {invoice.retailerOwnerName}
                    </div>
                  )}
                  <div className="text-muted-foreground mt-0.5">
                    {[
                      invoice.retailerAddress,
                      invoice.retailerPhone ? `Ph: ${invoice.retailerPhone}` : "",
                    ]
                      .filter(Boolean)
                      .join(" · ")}
                  </div>
                  {invoice.retailerFssai && (
                    <div className="mt-1 pt-1.5 border-t border-[#E7E2D6] text-[10px] font-mono text-muted-foreground">
                      Retailer FSSAI: {invoice.retailerFssai}
                    </div>
                  )}
                </div>

                {/* Line Items Table (Historical Invoice Items) */}
                <div className="border border-[#E7E2D6] rounded-xl overflow-hidden">
                  <table className="w-full text-left text-xs border-collapse">
                    <thead className="bg-[#FBF1DC] text-dairy-dark border-b border-[#E7E2D6]">
                      <tr>
                        <th className="py-2.5 px-3 font-bold text-[11px]">
                          Sr.
                        </th>
                        <th className="py-2.5 px-3 font-bold text-[11px]">
                          Product Name
                        </th>
                        <th className="py-2.5 px-2 text-center font-bold text-[11px]">
                          Unit
                        </th>
                        <th className="py-2.5 px-2 text-right font-bold text-[11px]">
                          Qty
                        </th>
                        <th className="py-2.5 px-2 text-right font-bold text-[11px]">
                          Unit Price
                        </th>
                        <th className="py-2.5 px-3 text-right font-bold text-[11px]">
                          Line Total
                        </th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[#E7E2D6] bg-white text-dairy-dark">
                      {invoice.items.length === 0 ? (
                        <tr>
                          <td
                            colSpan={6}
                            className="py-6 text-center text-muted-foreground"
                          >
                            No historical line items recorded.
                          </td>
                        </tr>
                      ) : (
                        invoice.items.map((it, idx) => (
                          <tr key={`${it.productId}-${idx}`}>
                            <td className="py-2.5 px-3 font-mono text-muted-foreground">
                              {idx + 1}
                            </td>
                            <td className="py-2.5 px-3">
                              <div className="font-bold text-primary">
                                {it.productName}
                              </div>
                              <div className="text-[10px] text-muted-foreground">
                                {it.crateCount} crate(s)
                              </div>
                            </td>
                            <td className="py-2.5 px-2 text-center text-muted-foreground">
                              {it.packSize}
                            </td>
                            <td className="py-2.5 px-2 text-right font-mono font-medium">
                              {it.quantity}
                            </td>
                            <td className="py-2.5 px-2 text-right font-mono font-medium">
                              ₹{it.unitPrice.toFixed(2)}
                            </td>
                            <td className="py-2.5 px-3 text-right font-mono font-bold">
                              ₹{it.lineTotal.toFixed(2)}
                            </td>
                          </tr>
                        ))
                      )}
                    </tbody>
                  </table>
                </div>

                {/* Financial Summary */}
                <div className="p-3.5 rounded-xl bg-[#FBF1DC] border border-[#E7E2D6] space-y-1.5 text-xs">
                  <div className="flex justify-between text-dairy-dark">
                    <span className="text-muted-foreground">Subtotal:</span>
                    <span className="font-mono font-medium">
                      ₹{invoice.subtotal.toFixed(2)}
                    </span>
                  </div>
                  <div className="flex justify-between text-dairy-dark">
                    <span className="text-muted-foreground">
                      Delivery Charge:
                    </span>
                    <span className="font-mono font-medium text-emerald-800">
                      {invoice.deliveryCharge > 0
                        ? `₹${invoice.deliveryCharge.toFixed(2)}`
                        : "FREE"}
                    </span>
                  </div>
                  <div className="pt-2 border-t border-[#E7E2D6] flex justify-between items-baseline">
                    <div>
                      <span className="font-bold text-sm text-primary block">
                        Total Invoice Amount:
                      </span>
                      <span className="text-[10px] text-muted-foreground">
                        Payment Method: {invoice.paymentMethod} · Order Payment:{" "}
                        {invoice.liveOrderPaymentStatus}
                      </span>
                    </div>
                    <span className="font-serif text-xl font-bold text-primary font-mono">
                      ₹{invoice.totalPayable.toFixed(2)}
                    </span>
                  </div>

                  <div className="pt-2 border-t border-dashed border-[#E7E2D6] grid grid-cols-2 gap-3 text-[11px]">
                    <div className="flex justify-between">
                      <span className="text-muted-foreground">
                        Amount Paid (to date):
                      </span>
                      <span className="font-mono font-bold text-emerald-800">
                        ₹{amountReceived.toFixed(2)}
                      </span>
                    </div>
                    <div className="flex justify-between">
                      <span className="text-muted-foreground">
                        Balance Due:
                      </span>
                      <span className="font-mono font-bold text-amber-900">
                        ₹{balanceDue.toFixed(2)}
                      </span>
                    </div>
                  </div>
                </div>

                {/* Statutory Producer Notice */}
                <div className="pt-3 border-t border-dashed border-[#E7E2D6] text-[10px] text-muted-foreground leading-relaxed text-center">
                  <p className="font-bold text-dairy-dark mb-0.5">
                    Non-GST Commercial Invoice Declaration
                  </p>
                  <p>
                    {invoice.returnMemo ||
                      "Pure agricultural dairy produce. Exempt from GST under current operations."}
                  </p>
                  {invoice.fssaiNumber && (
                    <div className="mt-1 font-mono text-[9px] text-muted-foreground">
                      FSSAI Registration: {invoice.fssaiNumber}
                    </div>
                  )}
                </div>
              </div>

              {/* Read-only Linked Payment Transactions */}
              {transactions.length > 0 && (
                <div className="max-w-2xl mx-auto bg-white rounded-2xl p-5 border border-dairy-subtle space-y-2.5 text-xs">
                  <div className="flex items-center gap-2 font-bold text-dairy-dark">
                    <History className="h-4 w-4 text-primary" />
                    <span>
                      Linked Payment Transactions (Read-Only ·{" "}
                      {transactions.length})
                    </span>
                  </div>
                  <div className="divide-y divide-dairy-subtle">
                    {transactions.map((tx) => (
                      <div
                        key={tx.id}
                        className="py-2 flex items-center justify-between gap-2"
                      >
                        <div>
                          <span className="font-mono font-bold text-primary">
                            {tx.txType} · {tx.paymentMethod}
                          </span>
                          <span className="ml-2 text-muted-foreground font-mono text-[11px]">
                            {tx.receiptNumber || tx.providerPaymentId || "—"}
                          </span>
                          <div className="text-[10px] text-muted-foreground">
                            {tx.createdAt}
                            {tx.recordedByAdminName
                              ? ` · Recorded by ${tx.recordedByAdminName}`
                              : ""}
                          </div>
                        </div>
                        <span className="font-mono font-bold text-emerald-800">
                          {tx.txType === "REFUND" ? "-" : "+"}₹
                          {tx.amount.toFixed(2)}
                        </span>
                      </div>
                    ))}
                  </div>
                </div>
              )}
            </>
          )}
        </div>

        {/* Modal footer */}
        <div className="px-6 py-3 bg-dairy-surface-low border-t border-dairy-subtle flex items-center justify-between shrink-0">
          <span className="text-xs text-muted-foreground flex items-center gap-1.5">
            <CheckCircle2 className="h-3.5 w-3.5 text-emerald-700" />
            <span>
              Viewing as <strong>{adminName}</strong>
            </span>
          </span>
          <button
            type="button"
            onClick={onClose}
            className="px-4 py-1.5 rounded-xl border border-dairy-subtle bg-white text-xs font-semibold text-dairy-dark hover:bg-dairy-surface"
          >
            Close
          </button>
        </div>
      </div>
    </div>
  );
}
