# YOG MILK — Master Task Backlog

---

## Completed Foundation Tasks (`YM-001` – `YM-008`)

| Task ID | Phase | Task Name | Priority | Status |
|---|---|---|---|---|
| **YM-001** | 1–2 | Master Planning, Business Rules & Decisions Log (`AGENTS.md`, `SHARED_DOCUMENTATION/`, `DECISIONS_LOG.md`) | P0 | `COMPLETED` |
| **YM-002** | 3–4 | Stitch UI/UX & Mock Frontend — Flutter Retailer App (`yog_milk_retailer`, 26 routes, 8 test files) | P0 | `COMPLETED` |
| **YM-003** | 3–4 | Stitch UI/UX & Mock Frontend — Admin Web Dashboard (`yog_milk_admin`, 15 routes, mock repos) | P0 | `COMPLETED` |
| **YM-004** | 5 | Supabase PostgreSQL Schema, RLS, Storage, Triggers, Views & Security Hardening (`000100`–`001300`) + `health` Edge Function | P0 | `COMPLETED` |
| **YM-005** | 6 | Admin RBAC Alignment & Live Business Settings (`001400`–`001600`, `BusinessSettingsService`, `/settings` Business/Dispatch tabs) | P0 | `COMPLETED` |
| **YM-006** | 6 | Real Admin Authentication & Live Acceptance (`middleware.ts`, `AuthContext.tsx`, `/login`, `/reset-password`, `STAGE_6_7C`) | P0 | `COMPLETED` |
| **YM-007** | 6 | Admin Retailer Management Steps 1–5 (`/retailers`, `/retailers/[id]`, 7 tabs, private doc preview/verify, profile edit) | P0 | `COMPLETED` |
| **YM-008** | 6 / 14 | Retailer Profile Audit & RLS Hardening (`001700`–`001900`, `admin_update_retailer_profile` RPC, `retailers_update_own_only` RLS) | P0 | `COMPLETED` |

---

## Remaining Implementation Backlog (`YM-009` – `YM-024`)

### YM-009 — Admin Catalog & Category Management Live Integration (`/catalog`)
- **Phase:** 7 (Product Catalogue & Pricing)
- **Priority:** `P0` (Critical Blocker — **RECOMMENDED NEXT TASK**)
- **Dependencies:** `YM-004`, `YM-006`
- **Description:** Connect `/catalog` (`categories`, `products`, and `product-images` Storage bucket) to live Supabase via `CatalogRepository` and `CatalogService`, replacing `lib/mock/admin-catalog.ts`.
- **Expected Files:** `yog_milk_admin/lib/contracts/product.ts`, `yog_milk_admin/lib/repositories/catalog-repository.ts`, `yog_milk_admin/lib/services/catalog-service.ts`, `yog_milk_admin/app/(dashboard)/catalog/page.tsx`, `yog_milk_admin/components/features/catalog/*`.
- **Implementation Steps:** Inspect `categories`/`products`/`product-images` RLS (`SUPER_ADMIN` & `WAREHOUSE_SUPERVISOR`); implement repository CRUD + signed/public image upload to `product-images`; wire `/catalog` with loading/error/empty states and RBAC gating.
- **Testing & Acceptance:** `typecheck`, `lint`, `build` exit 0; category & product create/edit/toggle/image upload persist in Supabase; unauthorized roles (`ACCOUNTS_EXECUTIVE`, `DISPATCH_COORDINATOR`) are read-only.
- **Status:** `COMPLETED` (2026-12-02)

### YM-010 — Admin Ordering Schedule Live Integration (`/schedule` & Header Gate)
- **Phase:** 8 (Cart & Order Management)
- **Priority:** `P0` | **Dependencies:** `YM-004`, `YM-006` | **Status:** `COMPLETED` (2026-12-02; interactive browser QA pending)
- **Description:** Connect `/schedule` and `Header` live ordering gate status to `ordering_schedules`, `ordering_schedule_exceptions`, and `is_ordering_window_open()`.
- **Expected Files:** `lib/contracts/schedule.ts`, `lib/repositories/schedule-repository.ts`, `lib/services/schedule-service.ts`, `app/(dashboard)/schedule/page.tsx`, `components/layout/Header.tsx`, `supabase/migrations/20261202002000_ordering_schedule_per_day_eval.sql`.
- **Acceptance Criteria:** `SUPER_ADMIN` & `DISPATCH_COORDINATOR` can update recurring hours/weekdays and add/edit/delete exceptions; `is_ordering_window_open()` honors per-day hours and exceptions server-side; `Header.tsx` reflects live schedule.

### YM-011 — Admin Order Management Live Integration (`/orders`)
- **Phase:** 8 | **Priority:** `P0` | **Dependencies:** `YM-009`, `YM-010` | **Status:** `COMPLETED` (2026-12-02; interactive browser QA pending)
- **Description:** Connected `/orders` and `OrderDetailStatusDialog` to live Supabase (`OrdersService`, `SupabaseOrdersRepository`) with server-side pagination/filtering/sorting, `admin_advance_order_status()`, `cancel_order_atomic()`, per-transition RBAC checks, and Realtime `orders` updates.

### YM-012 — Admin Delivery Dispatch Live Integration (`/deliveries`)
- **Phase:** 10 | **Priority:** `P0` | **Dependencies:** `YM-011` | **Status:** `COMPLETED` (2026-12-02; interactive browser/device QA pending)
- **Description:** Connected Admin `/deliveries`, `DeliveryUpdateDrawer`, and Flutter `DeliveryTrackingScreen` to existing `deliveries`, `delivery_status_history`, `assign_delivery_driver()`, `update_delivery_status()`, and `supabase_realtime` (`orders`, `deliveries`) with zero new migrations.

### YM-013 — Admin Manual COD & Payment Ledger Live Integration (`/payments`)
- **Phase:** 9 | **Priority:** `P0` | **Dependencies:** `YM-011`, `OD-005` / `OD-006` | **Status:** `COMPLETED` (2026-12-02; interactive browser QA pending)
- **Description:** Connected `/payments` to `payments`, `payment_transactions`, `orders`, `retailers`, and `record_manual_payment()` via `PaymentsService`, `SupabasePaymentsRepository`, `RecordPaymentModal`, and `PaymentDetailDrawer`.
- **Expected Files:** `lib/repositories/payments-repository.ts`, `lib/services/payments-service.ts`, `components/features/payments/RecordPaymentModal.tsx`, `components/features/payments/PaymentDetailDrawer.tsx`, `app/(dashboard)/payments/page.tsx`.
- **Acceptance Criteria:** Only `SUPER_ADMIN` / `ACCOUNTS_EXECUTIVE` can record COD collections; recording full settlement clears `has_pending_payment_block`.

### YM-014 — Admin Non-GST Invoices Live Integration (`/invoices`)
- **Phase:** 11 | **Priority:** `P1` | **Dependencies:** `YM-011`, `YM-013` | **Status:** `COMPLETED` (2026-12-02; `SUPER_ADMIN` browser QA passed, multi-role `TD-004` pending)
- **Description:** Connected `/invoices` to `invoices`, `invoice_items`, `payment_transactions`, and private `invoices` Storage bucket (`is_gst_exempt = TRUE`) with vector `jspdf` PDF generation, signed URLs, and `admin_generate_invoice_for_order` / `admin_attach_invoice_pdf` RPCs (`20261202002200`).
- **Expected Files:** `lib/repositories/invoices-repository.ts`, `lib/services/invoices-service.ts`, `lib/utils/invoice-pdf.ts`, `components/features/invoices/GenerateInvoiceModal.tsx`, `components/features/invoices/InvoicePreviewModal.tsx`, `app/(dashboard)/invoices/page.tsx`.
- **Acceptance Criteria:** Non-GST commercial bills render from live DB rows; zero GST fields; PDFs stored privately and accessed via signed URLs.

### YM-015 — Admin Dashboard KPIs, Notifications, Audit & Reports (`/`, `/notifications`, `/audit`, `/reports`, Shell Badges)
- **Phase:** 12–13 | **Priority:** `P1` | **Dependencies:** `YM-011`–`YM-014` | **Status:** `NOT_STARTED`
- **Description:** Connect `/`, `/notifications`, `/audit`, `/reports`, `Sidebar` counts, `Header` search, and `NotificationPanel` to `v_admin_dashboard_kpis`, `v_daily_revenue_summary`, `v_top_products_summary`, `audit_logs`, and `notifications`.
- **Acceptance Criteria:** Zero `lib/mock/*` imports remain in live dashboard pages or shell components.

### YM-016 — Admin Settings Remaining Inputs & Staff RBAC Management (`/settings`)
- **Phase:** 6 | **Priority:** `P2` | **Dependencies:** `YM-005`, `OD-007` | **Status:** `NOT_STARTED`
- **Description:** Add missing inputs (`escalation_email`, `delivery_fee`, `free_delivery_threshold`, `cod_max_order_amount`) and connect `STAFF_RBAC` tab to live `user_roles` + `profiles`.

### YM-017 — Razorpay Edge Functions (`create-razorpay-order`, `razorpay-webhook`)
- **Phase:** 9 | **Priority:** `P0` | **Dependencies:** `YM-004`, Owner Razorpay Keys & `OD-003`/`OD-004` | **Status:** `BLOCKED`
- **Description:** Implement Deno Edge Functions using `register_razorpay_order()` and HMAC-SHA256 verified `process_razorpay_payment_event()`.

### YM-018 — Notification & SMS Edge Functions (`send-push-notification`, `send-sms-msg91`)
- **Phase:** 6 & 12 | **Priority:** `P1` | **Dependencies:** `YM-004`, Owner MSG91 & Firebase Secrets | **Status:** `BLOCKED`
- **Description:** Implement Deno Edge Functions for FCM push delivery (`device_tokens`) and Supabase Auth Send SMS Hook via MSG91.

### YM-019 — Flutter `supabase_flutter` Core & Phone+OTP Auth Integration
- **Phase:** 6 | **Priority:** `P0` | **Dependencies:** `YM-018` (or Supabase dev test OTPs), `YM-007` | **Status:** `COMPLETED` (2026-12-02; live SMS OTP device QA pending MSG91/test OTP config)
- **Description:** Added `supabase_flutter`, `SupabaseBootstrap`, `PhoneUtils`, `SupabaseAuthRepository` (Phone+OTP, session restore, `profiles` + `retailers` registration), Realtime `retailers` status listener, lifecycle/manual refresh, and removed mock scenario helpers from production auth screens.

### YM-020 — Flutter Live Catalog, Schedule Gate & Home Integration
- **Phase:** 7–8 | **Priority:** `P0` | **Dependencies:** `YM-009`, `YM-010`, `YM-019` | **Status:** `COMPLETED` (2026-12-02; physical-device QA pending OTP config)
- **Description:** Resolved `TD-009` Android build (`id("org.jetbrains.kotlin.android")` + `kotlin.incremental=false`); implemented `SupabaseCatalogRepository` & `SupabaseScheduleRepository` (`is_ordering_window_open()` + IST evaluation + fail-closed error handling) and connected `HomeScreen`, `CatalogScreen`, `ProductDetailScreen`, `OperationalGateBanner`, `YogProductCard`, and app-resume refresh.

### YM-021 — Flutter Live Addresses, Cart, Order Placement & Delivery Tracking
- **Phase:** 8 & 10 | **Priority:** `P0` | **Dependencies:** `YM-011`, `YM-012`, `YM-020` | **Status:** `COMPLETED` (2026-12-02 for Cart, COD Checkout, Order History & Details; Delivery Tracking dispatch live-wiring awaits `YM-012`)
- **Description:** Implemented `SupabaseOrderRepository`, migration `20261202002100_order_idempotency_key.sql` (`place_retailer_order` idempotency + category visibility), live cart validation (`CartNotifier.validateAgainstCatalog`), idempotent COD checkout, live `OrdersListScreen`, `OrderDetailScreen`, `OrderSuccessScreen`, and Realtime `orders` sync.

### YM-022 — Flutter Live Razorpay Checkout, Payments & Invoices
- **Phase:** 9 & 11 | **Priority:** `P0` | **Dependencies:** `YM-013`, `YM-014`, `YM-017`, `YM-021` | **Status:** `NOT_STARTED`
- **Description:** Integrate `razorpay_flutter` with `create-razorpay-order`, live payment history, and Non-GST invoice downloads from `invoices` bucket.

### YM-023 — Flutter Live Notifications (FCM), Purchases Analytics & Localization Polish
- **Phase:** 12–13 | **Priority:** `P1` | **Dependencies:** `YM-018`, `YM-021` | **Status:** `NOT_STARTED`
- **Description:** Add `firebase_messaging` + `register_device_token()`, live `notifications`, live purchase analytics, and localize remaining English strings.

### YM-024 — Automated Tests, Multi-Role Acceptance, Security Audit & Production Launch
- **Phase:** 14–15 | **Priority:** `P0` | **Dependencies:** `YM-009`–`YM-023` | **Status:** `NOT_STARTED`
- **Description:** Add Admin unit/E2E tests, test all 4 admin roles + retailer flows end-to-end, verify `verify_audit_log_chain()`, and deploy production Supabase, Vercel, and Android release.
