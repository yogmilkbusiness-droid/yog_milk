# YM-014 — Admin Non-GST Invoice Management Implementation Report

**Date:** 2026-12-02  
**Milestone:** Milestone 4 — Financial Operations (`YM-014`)  
**Supabase Project:** `yog-milk-development` (`vnojbpbldezaxiszzgpc`)

---

## 1. Initial Database Inspection
- `public.invoices` (`id`, `invoice_number` UNIQUE, `order_id` UNIQUE FK -> `orders`, `retailer_id` FK -> `retailers`, `invoice_date`, `supplier_snapshot` JSONB, `retailer_snapshot` JSONB, `subtotal`, `delivery_fee`, `total_payable`, `amount_received`, `balance_due` GENERATED, `status` `invoice_status`, `is_gst_exempt` CHECK TRUE, `pdf_storage_path`, `version`, `created_at`, `updated_at`).
- `public.invoice_items` (`id`, `invoice_id` FK -> `invoices`, `product_id` FK -> `products`, `product_name`, `pack_size`, `quantity`, `crate_count`, `unit_price`, `line_total`).
- `public.invoice_status` enum: `'ISSUED' | 'PAID' | 'VOIDED'`.
- `public.seq_invoice_number` sequence (`INV-XXXXX` via `public.generate_code`).
- `place_retailer_order` (`20261202002100`) already inserts `invoices` + `invoice_items` at order creation, and `recompute_order_payment_totals` (`20261130000300`) updates `amount_received` and `status` (`PAID` / `VOIDED` / `ISSUED`) without mutating historical invoice totals.
- Private `'invoices'` Storage bucket (`public = FALSE`, 5MB limit, `application/pdf`) already had `invoices_read_own_or_admin` (`SELECT` for owning retailer or `is_admin_staff()`), but lacked admin PDF write policies and an admin-callable RPC to generate missing invoices or attach `pdf_storage_path`.

## 2. Existing Schema Reused
- `public.invoices`, `public.invoice_items`, `public.orders`, `public.order_items`, `public.payments`, `public.payment_transactions`, `public.retailers`, `public.business_settings`, `public.seq_invoice_number`.
- Zero duplicate tables created.

## 3. Existing RPCs / Functions Reused
- `public.generate_code('INV', 'public.seq_invoice_number', 5)`
- `public.get_public_business_info()`
- `public.has_admin_role(...)`
- `public.write_audit_log(...)`

## 4. Existing RLS & Storage Policies
- `invoices_select_own_or_admin` (`SELECT` on `public.invoices`)
- `invoice_items_select_own_or_admin` (`SELECT` on `public.invoice_items`)
- `invoices_read_own_or_admin` (`SELECT` on `storage.objects` for `bucket_id = 'invoices'`)

## 5. Files Created
- `supabase/migrations/20261202002200_invoice_admin_rpc_and_storage.sql`
- `yog_milk_admin/lib/utils/invoice-pdf.ts`
- `yog_milk_admin/lib/repositories/invoices-repository.ts`
- `yog_milk_admin/lib/services/invoices-service.ts`
- `yog_milk_admin/components/features/invoices/GenerateInvoiceModal.tsx`
- `yog_milk_admin/tests/invoices.test.ts`

## 6. Files Modified
- `yog_milk_admin/package.json` & `package-lock.json` (added `jspdf`)
- `yog_milk_admin/components/features/invoices/InvoicePreviewModal.tsx`
- `yog_milk_admin/app/(dashboard)/invoices/page.tsx`

## 7. Migrations & Justification
- `supabase/migrations/20261202002200_invoice_admin_rpc_and_storage.sql` (applied via `npx supabase db push --linked --yes`):
  - Adds `public.admin_generate_invoice_for_order(p_order_id UUID)` (`SECURITY DEFINER`, `search_path=""`) for `SUPER_ADMIN` / `ACCOUNTS_EXECUTIVE` to idempotently issue an invoice from historical `order_items` snapshots when an eligible non-cancelled order lacks an invoice.
  - Adds `public.admin_attach_invoice_pdf(p_invoice_id UUID, p_pdf_storage_path TEXT)` (`SECURITY DEFINER`, `search_path=""`) validating `<retailer_id>/<filename>.pdf`.
  - Adds `invoices_admin_insert` and `invoices_admin_update` policies on `storage.objects` (`bucket_id = 'invoices'`) for `SUPER_ADMIN` / `ACCOUNTS_EXECUTIVE`, avoiding any browser `service_role` usage.

## 8. PDF Implementation
- Implemented vector multi-page Non-GST Commercial Invoice PDF generation in `lib/utils/invoice-pdf.ts` using `jspdf`.
- Renders `INVOICE` + `Commercial Invoice (Non-GST)` header, configured supplier fields (`supplier_snapshot`), billed retailer details (`retailer_snapshot`), historical `invoice_items` table (`Sr.`, `Product Name`, `Unit`, `Qty`, `Unit Price`, `Line Total`), financial summary (`Subtotal`, `Delivery Charge`, `Total Invoice Amount`, `Amount Paid (to date)`, `Outstanding Balance`), and Non-GST agricultural dairy declaration.
- Uploads PDFs to private `invoices/<retailer_id>/<invoice_number>.pdf` and serves downloads via 300-second short-lived signed URLs (`createSignedUrl(..., 300)`).

## 9. Security Verification
- `admin_generate_invoice_for_order` and `admin_attach_invoice_pdf` enforce `SUPER_ADMIN` / `ACCOUNTS_EXECUTIVE` via `has_admin_role(...)` (`42501` on unauthorized calls) and `SET search_path TO ''`.
- `InvoicesService.canManageInvoices` gates UI mutations (`+ Generate Invoice`, `Archive PDF`) while PostgreSQL RLS/RPCs remain authoritative.
- Zero `service_role` keys used in frontend code; private PDFs never use permanently public URLs.

## 10. Test Results
- `node` / `tsx` unit tests (`npx tsx --test tests/invoices.test.ts`): **4/4 passed** (`exit 0`) covering historical `invoice_items` mapping, missing retailer / empty items handling, multi-page vector PDF generation (`%PDF-`), RBAC role checks, duplicate-generation idempotency, and PDF upload failure error propagation.

## 11. Build Results
- `npm run typecheck`: **Passed** (`exit 0`).
- `npm run lint`: **Passed** (`exit 0`, 2 pre-existing `<img>` warnings in `catalog/page.tsx` and `ProductDetailModal.tsx`).
- `npm run build`: **Passed** (`exit 0`, 18/18 routes compiled; `/invoices` = `145 kB`, First Load JS `311 kB`).
- Flutter regression (`flutter analyze` & `flutter test`): `No issues found!`, `109/109` tests passed (`exit 0`).

## 12. Known Limitations
- Flutter Retailer App `InvoicesListScreen` / `InvoiceNotifier` remains on `mock_engine` until the dedicated Flutter invoice milestone (`YM-022` / Flutter billing).
- `Header.tsx` invoice shortcut still imports `getMockInvoices` (`AUD-002` / `TD-002` shell cleanup).

## 13. Pending Owner Decisions
- Confirmation of final legal entity name, registered address, FSSAI number, and invoice terms in `business_settings` (`OD-002` / `OD-006`).
- Clarification on whether manual invoice voiding/re-issuance (`v2`) is required outside order cancellation.

## 14. Live E2E Verification Status
- Schema migration (`20261202002200`), Admin `typecheck`/`lint`/`build`, and `YM-014` unit tests (`4/4`) are verified passing.
- **Interactive browser QA** on `/invoices` was executed via Playwright CDP (`http://127.0.0.1:9222`, Chrome `158.0.8127.37`): Tests A, C, D, F **PASSED** with 0 console/network errors after fixing a `42883` `write_audit_log` signature mismatch in migration `20261202002300_fix_invoice_rpc_audit_log_signature.sql` and filtering `PENDING_CONFIGURATION` placeholders. Test B (un-invoiced order creation) and Test G (multi-role / cross-retailer accounts) remain partially blocked on `TD-004`. See [YM-014_FINAL_QA_REPORT.md](./YM-014_FINAL_QA_REPORT.md).
