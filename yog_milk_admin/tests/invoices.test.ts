import assert from "node:assert/strict";
import test from "node:test";
import { SupabaseClient } from "@supabase/supabase-js";
import { mapInvoiceRow } from "../lib/repositories/invoices-repository";
import { InvoicesService } from "../lib/services/invoices-service";
import { generateCommercialInvoicePdf } from "../lib/utils/invoice-pdf";

test("mapInvoiceRow preserves historical invoice_items pricing and computes balances", () => {
  const mapped = mapInvoiceRow({
    id: "inv-uuid-1",
    invoice_number: "INV-02001",
    order_id: "ord-uuid-1",
    retailer_id: "ret-uuid-1",
    invoice_date: "2026-12-02",
    supplier_snapshot: {
      firm_name: "YOG MILK",
      legal_entity_name: "Yog Milk Agro Dairy",
      fssai: "11524022000189",
      address: "Nashik Hub",
    },
    retailer_snapshot: {
      business_name: "Om Sai Dairy",
      owner_name: "Suresh Patil",
      area: "Kothrud",
      phone: "+919876543210",
      address: "Shop 4, Kothrud",
    },
    subtotal: "1200.00",
    delivery_fee: "0.00",
    total_payable: "1200.00",
    amount_received: "500.00",
    balance_due: "700.00",
    status: "ISSUED",
    is_gst_exempt: true,
    pdf_storage_path: null,
    version: "v1 (Original)",
    created_at: "2026-12-02T05:00:00Z",
    orders: {
      id: "ord-uuid-1",
      order_code: "YM-010001",
      order_status: "CONFIRMED",
      payment_method: "COD",
      payment_status: "PARTIALLY_PAID",
      amount_paid: "500.00",
      scheduled_slot: "Morning 05:30 - 07:30",
      delivery_address: "Shop 4, Kothrud",
      deliveries: null,
    },
    retailers: null,
    invoice_items: [
      {
        id: "item-1",
        product_id: "prod-1",
        product_name: "A2 Gir Cow Milk (Historical Name)",
        pack_size: "1L Pouch",
        quantity: 20,
        crate_count: 2,
        unit_price: "60.00",
        line_total: "1200.00",
      },
    ],
  });

  assert.equal(mapped.invoiceNumber, "INV-02001");
  assert.equal(mapped.orderCode, "YM-010001");
  assert.equal(mapped.totalPayable, 1200);
  assert.equal(mapped.amountReceived, 500);
  assert.equal(mapped.balanceDue, 700);
  assert.equal(mapped.isGstExempt, true);
  assert.equal(mapped.items.length, 1);
  assert.equal(mapped.items[0].productName, "A2 Gir Cow Milk (Historical Name)");
  assert.equal(mapped.items[0].unitPrice, 60);
});

test("mapInvoiceRow handles missing retailer snapshot & empty items gracefully", () => {
  const mapped = mapInvoiceRow({
    id: "inv-uuid-2",
    invoice_number: "INV-02002",
    order_id: "ord-uuid-2",
    retailer_id: "ret-uuid-2",
    invoice_date: "2026-12-02",
    supplier_snapshot: null,
    retailer_snapshot: null,
    subtotal: 0,
    delivery_fee: 0,
    total_payable: 0,
    amount_received: 0,
    balance_due: 0,
    status: "VOIDED",
    is_gst_exempt: true,
    pdf_storage_path: null,
    version: "v1 (Original)",
    created_at: "2026-12-02T05:00:00Z",
    orders: null,
    retailers: null,
    invoice_items: [],
  });

  assert.equal(mapped.retailerBusinessName, "Unknown Retailer");
  assert.equal(mapped.orderCode, "—");
  assert.equal(mapped.items.length, 0);
  assert.equal(mapped.invoiceStatus, "VOIDED");
});

test("generateCommercialInvoicePdf produces valid multi-page non-GST PDF", async () => {
  const items = Array.from({ length: 38 }).map((_, i) => ({
    productId: `p-${i}`,
    productName: `Fresh Dairy SKU #${i + 1}`,
    packSize: "500ml",
    quantity: 10,
    crateCount: 1,
    unitPrice: 30,
    lineTotal: 300,
  }));

  const blob = generateCommercialInvoicePdf({
    invoiceNumber: "INV-02099",
    invoiceDate: "2026-12-02",
    orderId: "ord-99",
    orderCode: "YM-010099",
    firmName: "YOG MILK",
    firmTagline: "From Nature to Nourish You",
    firmAddress: "Nashik Central Hub",
    fssaiNumber: "11524022000189",
    retailerId: "ret-99",
    retailerBusinessName: "Shree Krishna Dairy",
    retailerOwnerName: "Ramesh Kulkarni",
    retailerAddress: "Hadapsar, Pune",
    retailerArea: "Hadapsar",
    retailerPhone: "+919822001122",
    items,
    subtotal: 11400,
    deliveryCharge: 0,
    totalPayable: 11400,
    amountReceived: 4000,
    balanceDue: 7400,
    paymentMethod: "COD",
    paymentStatus: "PENDING",
    invoiceStatus: "ISSUED",
    isGstExempt: true,
    billTitle: "Commercial Invoice / Delivery Memo",
    version: "v1 (Original)",
  });

  assert.ok(blob.size > 1500, "Generated PDF should be non-empty");
  const textHeader = await blob.slice(0, 8).text();
  assert.ok(textHeader.startsWith("%PDF-"), "Output must be a real PDF header");
});

test("InvoicesService enforces RBAC roles and validates inputs", async () => {
  const fakeSupabase = {
    rpc: async (fnName: string) => {
      if (fnName === "admin_generate_invoice_for_order") {
        return {
          data: {
            success: true,
            already_exists: true,
            invoice_id: "inv-existing",
            invoice_number: "INV-02001",
          },
          error: null,
        };
      }
      return { data: null, error: { message: "Unexpected RPC" } };
    },
    storage: {
      from: () => ({
        upload: async () => ({ error: { message: "Bucket write denied" } }),
        createSignedUrl: async () => ({
          data: { signedUrl: "https://signed.example/inv.pdf?token=123" },
          error: null,
        }),
      }),
    },
  } as unknown as SupabaseClient;

  const service = new InvoicesService(fakeSupabase);

  assert.equal(service.canManageInvoices("SUPER_ADMIN"), true);
  assert.equal(service.canManageInvoices("ACCOUNTS_EXECUTIVE"), true);
  assert.equal(service.canManageInvoices("DISPATCH_COORDINATOR"), false);
  assert.equal(service.canManageInvoices("WAREHOUSE_SUPERVISOR"), false);
  assert.equal(service.canManageInvoices(null), false);

  await assert.rejects(() => service.generateInvoiceForOrder(""), /required/i);
  await assert.rejects(() => service.getInvoiceDetail(""), /required/i);
  await assert.rejects(() => service.getSignedPdfUrl(""), /No PDF/i);

  const dupRes = await service.generateInvoiceForOrder("ord-1");
  assert.equal(dupRes.alreadyExists, true);
  assert.equal(dupRes.invoiceNumber, "INV-02001");

  const signed = await service.getSignedPdfUrl("ret-1/INV-02001.pdf");
  assert.ok(signed.includes("token=123"));

  // PDF upload failure must throw without silently succeeding
  const sampleInv = mapInvoiceRow({
    id: "inv-1",
    invoice_number: "INV-02001",
    order_id: "ord-1",
    retailer_id: "ret-1",
    invoice_date: "2026-12-02",
    supplier_snapshot: null,
    retailer_snapshot: null,
    subtotal: 100,
    delivery_fee: 0,
    total_payable: 100,
    amount_received: 0,
    balance_due: 100,
    status: "ISSUED",
    is_gst_exempt: true,
    pdf_storage_path: null,
    version: "v1 (Original)",
    created_at: "2026-12-02T05:00:00Z",
    orders: null,
    retailers: null,
    invoice_items: [],
  });

  await assert.rejects(
    () => service.generateAndArchivePdf(sampleInv),
    /PDF upload failed/i
  );
});
