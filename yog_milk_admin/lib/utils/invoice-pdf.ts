import { jsPDF } from "jspdf";
import { CommercialInvoice } from "@/lib/contracts/invoice";

export interface PdfInvoiceData extends CommercialInvoice {
  supplierEmail?: string;
  supplierPhone?: string;
  supplierLegalName?: string;
  invoiceStatus?: "ISSUED" | "PAID" | "VOIDED";
  returnMemo?: string;
}

function formatInr(amount: number): string {
  return `Rs. ${amount.toFixed(2)}`;
}

/**
 * Generates a vector Non-GST Commercial Invoice PDF using jsPDF.
 * Supports automatic multi-page wrapping and preserves historical line items.
 * Zero GST / HSN / CGST / SGST / IGST fields.
 */
export function generateCommercialInvoicePdf(invoice: PdfInvoiceData): Blob {
  const doc = new jsPDF({ orientation: "portrait", unit: "mm", format: "a4" });
  const pageWidth = doc.internal.pageSize.getWidth();
  const pageHeight = doc.internal.pageSize.getHeight();
  const marginX = 14;
  const contentWidth = pageWidth - marginX * 2;
  let y = 14;

  const ensureSpace = (neededMm: number, repeatTableHeader = false) => {
    if (y + neededMm <= pageHeight - 16) return;
    doc.addPage();
    y = 16;
    if (repeatTableHeader) {
      drawTableHeader();
    }
  };

  // Top Royal Navy Header Bar
  doc.setFillColor(5, 18, 86); // #051256
  doc.rect(0, 0, pageWidth, 30, "F");

  doc.setTextColor(255, 255, 255);
  doc.setFont("helvetica", "bold");
  doc.setFontSize(18);
  doc.text(invoice.firmName || "YOG MILK", marginX, 13);

  doc.setFont("helvetica", "normal");
  doc.setFontSize(9);
  doc.text(invoice.firmTagline || "From Nature to Nourish You", marginX, 19);

  if (invoice.fssaiNumber) {
    doc.setFontSize(8);
    doc.text(`FSSAI Reg: ${invoice.fssaiNumber}`, marginX, 25);
  }

  // Right-aligned Document Title
  doc.setFont("helvetica", "bold");
  doc.setFontSize(16);
  doc.text("INVOICE", pageWidth - marginX, 13, { align: "right" });
  doc.setFont("helvetica", "normal");
  doc.setFontSize(8.5);
  doc.text("Commercial Invoice (Non-GST)", pageWidth - marginX, 19, {
    align: "right",
  });
  doc.text(
    `Status: ${invoice.invoiceStatus ?? invoice.paymentStatus}`,
    pageWidth - marginX,
    25,
    { align: "right" }
  );

  y = 38;

  // Supplier & Invoice Metadata Row
  doc.setTextColor(30, 35, 50);
  doc.setFont("helvetica", "bold");
  doc.setFontSize(9);
  doc.text("FROM (SUPPLIER)", marginX, y);
  doc.text("INVOICE DETAILS", pageWidth / 2 + 6, y);

  y += 5;
  doc.setFont("helvetica", "normal");
  doc.setFontSize(8.5);

  const supplierLines: string[] = [
    invoice.supplierLegalName || invoice.firmName || "YOG MILK",
  ];
  if (invoice.firmAddress) supplierLines.push(invoice.firmAddress);
  if (invoice.supplierPhone) supplierLines.push(`Phone: ${invoice.supplierPhone}`);
  if (invoice.supplierEmail) supplierLines.push(`Email: ${invoice.supplierEmail}`);

  const wrappedSupplier = doc.splitTextToSize(
    supplierLines.join("\n"),
    contentWidth / 2 - 4
  );
  doc.text(wrappedSupplier, marginX, y);

  const metaLines = [
    `Invoice No: ${invoice.invoiceNumber}`,
    `Invoice Date: ${invoice.invoiceDate}`,
    `Order Ref: ${invoice.orderCode}`,
    `Version: ${invoice.version}`,
  ];
  doc.text(metaLines, pageWidth / 2 + 6, y);

  y += Math.max(wrappedSupplier.length, metaLines.length) * 4.2 + 6;

  // Billed To Box
  doc.setFillColor(248, 249, 255);
  doc.setDrawColor(220, 224, 238);
  const retailerLines: string[] = [invoice.retailerBusinessName];
  if (invoice.retailerOwnerName) {
    retailerLines.push(`Proprietor: ${invoice.retailerOwnerName}`);
  }
  if (invoice.retailerAddress) retailerLines.push(invoice.retailerAddress);
  if (invoice.retailerPhone) retailerLines.push(`Phone: ${invoice.retailerPhone}`);
  if (invoice.retailerFssai) {
    retailerLines.push(`Retailer FSSAI: ${invoice.retailerFssai}`);
  }
  const wrappedRetailer = doc.splitTextToSize(
    retailerLines.join("\n"),
    contentWidth - 8
  );
  const billBoxHeight = 9 + wrappedRetailer.length * 4.2;

  ensureSpace(billBoxHeight + 6);
  doc.roundedRect(marginX, y, contentWidth, billBoxHeight, 2, 2, "FD");
  doc.setFont("helvetica", "bold");
  doc.setFontSize(8.5);
  doc.setTextColor(5, 18, 86);
  doc.text("BILLED TO (RETAILER)", marginX + 4, y + 5.5);

  doc.setFont("helvetica", "normal");
  doc.setTextColor(30, 35, 50);
  doc.text(wrappedRetailer, marginX + 4, y + 10.5);

  y += billBoxHeight + 7;

  // Table Column Positions
  const colSr = marginX + 2;
  const colName = marginX + 14;
  const colUnit = marginX + 94;
  const colQty = marginX + 126;
  const colPrice = marginX + 150;
  const colTotal = pageWidth - marginX - 2;

  function drawTableHeader() {
    doc.setFillColor(251, 241, 220); // Warm cream header
    doc.setDrawColor(225, 215, 195);
    doc.rect(marginX, y, contentWidth, 8, "FD");
    doc.setFont("helvetica", "bold");
    doc.setFontSize(8);
    doc.setTextColor(30, 35, 50);
    doc.text("Sr.", colSr, y + 5.3);
    doc.text("Product Name", colName, y + 5.3);
    doc.text("Unit", colUnit, y + 5.3);
    doc.text("Qty", colQty, y + 5.3, { align: "right" });
    doc.text("Unit Price", colPrice, y + 5.3, { align: "right" });
    doc.text("Line Total", colTotal, y + 5.3, { align: "right" });
    y += 8;
  }

  ensureSpace(20);
  drawTableHeader();

  doc.setFont("helvetica", "normal");
  doc.setFontSize(8.5);

  if (invoice.items.length === 0) {
    ensureSpace(10);
    doc.text("No line items recorded.", marginX + 4, y + 6);
    y += 10;
  } else {
    invoice.items.forEach((item, index) => {
      const nameLines = doc.splitTextToSize(item.productName, 76);
      const rowHeight = Math.max(7.5, nameLines.length * 4.2 + 3);
      ensureSpace(rowHeight + 2, true);

      doc.setDrawColor(235, 238, 245);
      doc.line(marginX, y + rowHeight, pageWidth - marginX, y + rowHeight);

      doc.setTextColor(30, 35, 50);
      doc.text(String(index + 1), colSr, y + 5);
      doc.text(nameLines, colName, y + 5);
      doc.text(item.packSize || "-", colUnit, y + 5);
      doc.text(String(item.quantity), colQty, y + 5, { align: "right" });
      doc.text(formatInr(item.unitPrice), colPrice, y + 5, { align: "right" });
      doc.setFont("helvetica", "bold");
      doc.text(formatInr(item.lineTotal), colTotal, y + 5, { align: "right" });
      doc.setFont("helvetica", "normal");

      y += rowHeight;
    });
  }

  y += 6;

  // Financial Summary Box
  const amountReceived = invoice.amountReceived ?? 0;
  const balanceDue =
    invoice.balanceDue ?? Math.max(0, invoice.totalPayable - amountReceived);

  ensureSpace(42);
  const summaryWidth = 86;
  const summaryX = pageWidth - marginX - summaryWidth;

  doc.setFillColor(251, 241, 220);
  doc.setDrawColor(225, 215, 195);
  doc.roundedRect(summaryX, y, summaryWidth, 36, 2, 2, "FD");

  let sy = y + 6;
  doc.setFont("helvetica", "normal");
  doc.setFontSize(8.5);
  doc.setTextColor(70, 75, 90);
  doc.text("Subtotal:", summaryX + 4, sy);
  doc.text(formatInr(invoice.subtotal), summaryX + summaryWidth - 4, sy, {
    align: "right",
  });

  sy += 5.5;
  doc.text("Delivery Charge:", summaryX + 4, sy);
  doc.text(
    invoice.deliveryCharge > 0 ? formatInr(invoice.deliveryCharge) : "FREE",
    summaryX + summaryWidth - 4,
    sy,
    { align: "right" }
  );

  sy += 6;
  doc.setDrawColor(205, 195, 175);
  doc.line(summaryX + 4, sy - 2, summaryX + summaryWidth - 4, sy - 2);
  doc.setFont("helvetica", "bold");
  doc.setFontSize(9.5);
  doc.setTextColor(5, 18, 86);
  doc.text("Total Invoice Amount:", summaryX + 4, sy + 2);
  doc.text(formatInr(invoice.totalPayable), summaryX + summaryWidth - 4, sy + 2, {
    align: "right",
  });

  sy += 7.5;
  doc.setFont("helvetica", "normal");
  doc.setFontSize(8);
  doc.setTextColor(30, 110, 65);
  doc.text("Amount Paid (to date):", summaryX + 4, sy);
  doc.text(formatInr(amountReceived), summaryX + summaryWidth - 4, sy, {
    align: "right",
  });

  sy += 5;
  doc.setTextColor(balanceDue > 0 ? 180 : 30, balanceDue > 0 ? 60 : 110, 30);
  doc.setFont("helvetica", "bold");
  doc.text("Outstanding Balance:", summaryX + 4, sy);
  doc.text(formatInr(balanceDue), summaryX + summaryWidth - 4, sy, {
    align: "right",
  });

  // Payment Context on Left Side
  doc.setFont("helvetica", "bold");
  doc.setFontSize(8.5);
  doc.setTextColor(30, 35, 50);
  doc.text("PAYMENT CONTEXT", marginX, y + 6);
  doc.setFont("helvetica", "normal");
  doc.setFontSize(8);
  doc.text(`Payment Method: ${invoice.paymentMethod}`, marginX, y + 12);
  doc.text(
    `Collection Status: ${invoice.paymentStatus}`,
    marginX,
    y + 17
  );
  if (invoice.dispatchSlot) {
    doc.text(`Delivery Slot: ${invoice.dispatchSlot}`, marginX, y + 22);
  }

  y += 44;

  // Footer Declaration (Strict Non-GST)
  ensureSpace(22);
  doc.setDrawColor(220, 224, 238);
  doc.line(marginX, y, pageWidth - marginX, y);
  y += 5;
  doc.setFont("helvetica", "bold");
  doc.setFontSize(8);
  doc.setTextColor(5, 18, 86);
  doc.text("NON-GST COMMERCIAL INVOICE DECLARATION", marginX, y);
  y += 4.5;
  doc.setFont("helvetica", "normal");
  doc.setFontSize(7.5);
  doc.setTextColor(95, 100, 115);
  const declaration =
    invoice.returnMemo ||
    "Pure agricultural dairy produce. Exempt from GST under current operations. This is a commercial invoice / delivery memo without GST.";
  const wrappedDecl = doc.splitTextToSize(declaration, contentWidth);
  doc.text(wrappedDecl, marginX, y);
  y += wrappedDecl.length * 3.8 + 2;
  doc.text("Thank you for partnering with Yog Milk.", marginX, y);

  return doc.output("blob");
}
