# YM-015 — Retailer Flutter Invoice Access Implementation Report

**Date:** 2026-12-02  
**Milestone:** `YM-015` — Retailer Flutter Invoice Access  
**Supabase Project:** `yog-milk-development` (`vnojbpbldezaxiszzgpc`)  
**Final Status:** **IMPLEMENTATION COMPLETE — QA PENDING**

---

## 1. Files Inspected
- `yog_milk_retailer/pubspec.yaml`
- `yog_milk_retailer/lib/src/core/router/app_router.dart`
- `yog_milk_retailer/lib/src/core/orders/supabase_order_repository.dart`
- `yog_milk_retailer/lib/src/core/mock_engine/contracts/invoice_repository.dart`
- `yog_milk_retailer/lib/src/core/mock_engine/invoice_controller.dart`
- `yog_milk_retailer/lib/src/core/localization/app_localizations.dart`
- `yog_milk_retailer/lib/src/features/invoices/` (`invoices_list_screen.dart`, `invoice_detail_screen.dart`, `invoice_preview_screen.dart`)
- `yog_milk_retailer/lib/src/features/orders/order_detail_screen.dart`
- `yog_milk_retailer/lib/src/features/account/account_screen.dart`

## 2. Existing Architecture & Database Objects Reused
- **Flutter Architecture:** Riverpod (`StateNotifierProvider`), GoRouter (`/invoices`, `/invoices/:invoiceId`, `/invoices/:invoiceId/preview`), `SupabaseBootstrap.clientOrNull`, `AppColors` / `AppTypography`, and `AppLocalizations` (`en`, `hi`, `mr`).
- **Database Objects Reused (Zero New Tables / RPCs / Migrations):**
  - `public.invoices` & `public.invoice_items` (RLS `invoices_select_own_or_admin`, `invoice_items_select_own_or_admin`)
  - `public.orders` & `public.deliveries` & `public.retailers`
  - Private `'invoices'` Storage bucket (RLS `invoices_read_own_or_admin` scoping reads to `<retailer_id>/*`)
  - `public.orders` Realtime updates (`supabase_realtime`)

## 3. Implementation Summary
- **Repository (`lib/src/core/invoices/supabase_invoice_repository.dart`):**
  - `getInvoicesPage()` with backend-side search (`invoice_number`), status filter (`ALL | PAID | ISSUED | VOIDED`), IST date filter (`ALL | TODAY | THIS_MONTH | LAST_30_DAYS`), and `.range(from, to)` pagination.
  - `getSummaryStats()` backend-derived totals (`totalBilled`, `totalPaid`, `totalDue`, `totalCount`, `paidCount`, `issuedCount`, `voidedCount`).
  - `getInvoiceByIdOrRef()` resolving by UUID, `invoice_number`, or originating `order_code`.
  - `createAuthorizedSignedPdfUrl(invoiceId)` re-querying `public.invoices` under RLS before calling `createSignedUrl(path, 300)` (never persisted or logged) and `downloadArchivedPdfBytes(invoiceId)`.
  - `mapInvoiceRow()` preserving historical `invoice_items`, `supplier_snapshot`, `retailer_snapshot`, and filtering `PENDING_CONFIGURATION` placeholders.
- **PDF Builder (`lib/src/core/invoices/invoice_pdf_builder.dart`):**
  - Multi-page Non-GST Commercial Invoice vector PDF generator (`package:pdf`) used when an invoice's `pdf_storage_path` is not yet archived.
- **Provider (`lib/src/core/mock_engine/invoice_controller.dart`):**
  - `InvoiceNotifier` + `invoiceMetaProvider` (`InvoicesMetaNotifier`) with live Supabase queries, pagination (`loadMore`), pull-to-refresh (`refresh`), Realtime subscription, and typed `AuthException` / `PostgrestException` / network error surfacing (zero mock fallback when `isLiveBacked == true`).
- **Screens & Navigation:**
  - `InvoicesListScreen`: pull-to-refresh, loading skeleton, empty state, error/auth retry state, search, status/date filters, `Load More`, PDF availability badge, amount paid & balance due.
  - `InvoiceDetailScreen`: async fetch by ID/number/orderCode, historical `invoice_items` & snapshots, `Subtotal`, `Delivery Charges`, `Invoice Total`, `Amount Paid`, `Outstanding Balance`, `View Order`, and `Preview Invoice` / `Download PDF`.
  - `InvoicePreviewScreen`: native `PdfPreview` viewer (`printing`), Download to device (`path_provider`), Android Share (`Printing.sharePdf`), Print, and error + Retry on expired/failed signed URLs.
  - `OrderDetailScreen`: updated invoice action buttons to open `/invoices/${order.invoiceNumber ?? order.orderCode}`.
- **Localization (`app_localizations.dart`):**
  - Added English (`en`), Hindi (`hi`), and Marathi (`mr`) translations for all invoice labels, statuses, actions, and error/empty states.

## 4. Verification Results
- **`flutter analyze`:** `No issues found!` (`exit 0`)
- **`flutter test`:** **114/114 tests passed** (`exit 0`), including `test/live_invoices_test.dart` (`5` tests), `test/financial_communication_test.dart`, and `test/responsive_overflow_audit_test.dart` (`360x740 @ 1.15x`).
- **`flutter build apk --debug --no-pub`:** **Passed** (`exit 0`, `build\app\outputs\flutter-apk\app-debug.apk`).
- **Admin Code:** Untouched (`0` Admin files modified).
- **Physical-Device / Interactive Retailer QA & Cross-Retailer A/B Live Execution:** **BLOCKED / PENDING** (`TD-004` / `YM-018` — no physical Android device attached and live SMS OTP / Retailer A & B test phone numbers are not yet provisioned).

## 5. Remaining Risks & Limitations
- Cross-retailer RLS & private Storage signed URL isolation are enforced by PostgreSQL (`invoices_select_own_or_admin`, `invoices_read_own_or_admin`), but live multi-retailer OTP execution remains pending `TD-004` / `YM-018`.
- Physical-device Android share-sheet & PDF file download UX should be verified once an Android device/emulator with a test OTP session is connected.
