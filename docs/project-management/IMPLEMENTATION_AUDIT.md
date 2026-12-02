# YOG MILK — Implementation Audit

*Verified Audit Date: 2026-12-02*

---

## 1. Flutter Retailer Application (`yog_milk_retailer/`)

### Stack & Dependencies (`pubspec.yaml`)
- Dart `^3.11.0`, `flutter_riverpod: ^2.6.1`, `go_router: ^17.5.0`, `intl: ^0.20.2`, `fl_chart: ^1.3.0`, `shared_preferences: ^2.5.6`, `flutter_svg: ^2.3.2`, `cached_network_image: ^3.4.1`, `equatable: ^3.0.0`.
- **Missing External SDKs:** No `supabase_flutter`, `razorpay_flutter`, `firebase_core`, or `firebase_messaging`.

### Module Classification
- **Routing (`lib/src/core/router/app_router.dart`):** 26 GoRouter routes with `AuthStatus.approved` guard. **Completely implemented (mock auth state)**.
- **Design System & Localization:** Material 3 `AppTheme.lightTheme`, 22 reusable widgets (`lib/src/core/design_system/widgets/`), `AppLocalizations` (`en`, `hi`, `mr`) + `LocaleNotifier`. **Completely implemented** (minor hardcoded English strings in `OnboardingScreen`, `InvoicePreviewScreen`, `DeliveryTrackingScreen`).
- **Mock Engine (`lib/src/core/mock_engine/`):**
  - `MockStorageService` (`SharedPreferences`), `MockLatencyConfig`, `MockAuthRepository` (OTP `123456`/`000000`), `AuthNotifier`, `CatalogNotifier`, `CartNotifier`, `OrdersNotifier`, `InvoiceNotifier`, `PaymentNotifier`, `NotificationNotifier`, `AddressNotifier`, `ScheduleNotifier`, `PurchaseAnalyticsController`.
- **Screens (`lib/src/features/`):**
  - **Using mock data:** `SplashScreen`, `WelcomeScreen`, `OtpVerificationScreen`, `RetailerRegistrationScreen`, `ApprovalPendingScreen`, `HomeScreen`, `CatalogScreen`, `ProductDetailScreen`, `CartScreen`, `CheckoutScreen`, `VerifyingPaymentScreen`, `PaymentFailedScreen`, `OrdersListScreen`, `OrderDetailScreen`, `OrderSuccessScreen`, `DeliveryTrackingScreen`, `InvoicesListScreen`, `InvoiceDetailScreen`, `InvoicePreviewScreen`, `PaymentHistoryScreen`, `NotificationsScreen`, `AccountScreen`, `AccountStatusScreen`, `AccountOnHoldScreen`, `AddressManagementScreen`, `BusinessInfoScreen`, `PurchasesScreen`.
  - **UI-only:** `OnboardingScreen`, `FoundationPreviewScreen`.
  - **Connected to Supabase:** None.
- **Tests (`test/`):** 8 test files exist (`widget_test.dart`, `phone_auth_onboarding_test.dart`, `product_discovery_cart_test.dart`, `checkout_order_management_test.dart`, `financial_communication_test.dart`, `account_analytics_features_test.dart`, `account_on_hold_and_cutoff_dialog_test.dart`, `responsive_overflow_audit_test.dart`). *Note: `flutter analyze` / `flutter test` hung in the Windows sandbox and require host-terminal verification.*

---

## 2. Admin Web Dashboard (`yog_milk_admin/`)

### Stack & Dependencies (`package.json`)
- Next.js `14.2.20`, React `^18.3.1`, TypeScript `^5.6.3`, `@supabase/ssr: ^0.12.7`, `@supabase/supabase-js: ^2.120.0`, Tailwind CSS `^3.4.14`, Zod `^3.23.8`, Recharts `^2.13.3`, TanStack Table `^8.20.5`.
- **Test Runner:** None configured (`typecheck` and `lint` exist; no unit/E2E test runner).

### Module Classification
- **Connected to Supabase:**
  - `/login` (`app/login/page.tsx`), `/reset-password` (`app/reset-password/page.tsx`), `middleware.ts`, `AuthContext.tsx`, `lib/auth/admin-rbac.ts`, `app/(dashboard)/layout.tsx`.
  - `/retailers` (`app/(dashboard)/retailers/page.tsx`) & `/retailers/[id]` (`app/(dashboard)/retailers/[id]/page.tsx`) via `RetailersService` + `SupabaseRetailersRepository`.
- **Partially Implemented (Hybrid Supabase + Mock):**
  - `/settings` (`app/(dashboard)/settings/page.tsx`): `BUSINESS` & `DISPATCH_DEFAULTS` tabs use `BusinessSettingsService` + `SupabaseBusinessSettingsRepository`; `STAFF_RBAC` tab uses `lib/mock/admin-settings-repo.ts`.
  - Layout Shell (`Sidebar.tsx`, `Header.tsx`, `NotificationPanel.tsx`): Auth uses Supabase; badges/search/notifications still read `lib/mock/*`.
- **Using Mock Data:**
  - `/` (`app/(dashboard)/page.tsx`), `/catalog`, `/schedule`, `/orders`, `/payments`, `/deliveries`, `/invoices`, `/notifications`, `/reports`, `/audit`.
- **UI-Only:**
  - `/components-showcase` (`app/(dashboard)/components-showcase/page.tsx`).

### Build Verification (Verified 2026-12-02)
- `npm run typecheck`: Exit 0 (0 errors).
- `npm run lint`: Exit 0 (0 errors; 4 pre-existing `@next/next/no-img-element` warnings in catalog files).
- `npm run build`: Exit 0 (all 18 routes + Middleware compiled).

---

## 3. Supabase Backend (`supabase/`)

- **Migrations:** 19 sequential migrations (`20261130000100` through `20261202001900`) applied on `yog-milk-development` (`vnojbpbldezaxiszzgpc`).
- **Tables (23, all RLS enabled):** `profiles`, `user_roles`, `retailers`, `retailer_addresses`, `retailer_documents`, `retailer_timeline_events`, `categories`, `products`, `ordering_schedules`, `ordering_schedule_exceptions`, `orders`, `order_items`, `order_status_history`, `payments`, `payment_transactions`, `payment_webhook_events`, `deliveries`, `delivery_status_history`, `invoices`, `invoice_items`, `notifications`, `business_settings`, `audit_logs`, `device_tokens`.
- **Reporting Views (4, `security_invoker = TRUE`):** `v_admin_dashboard_kpis`, `v_retailer_360_summary`, `v_daily_revenue_summary`, `v_top_products_summary`.
- **Functions / RPCs (41):** Including `place_retailer_order`, `admin_advance_order_status`, `cancel_order_atomic`, `assign_delivery_driver`, `update_delivery_status`, `record_manual_payment`, `record_payment_refund`, `register_razorpay_order`, `process_razorpay_payment_event`, `admin_update_retailer_status`, `admin_verify_retailer_document`, `admin_update_retailer_profile`, `write_audit_log`, `verify_audit_log_chain`.
- **Storage Buckets (4):** `product-images` (public read), `retailer-documents` (private), `invoices` (private), `payment-receipts` (private).
- **Edge Functions:** `health` deployed; `create-razorpay-order`, `razorpay-webhook`, `send-push-notification`, `send-sms-msg91` not yet created.
- **`DATABASE/schema.sql`:** Preserved at 0 bytes per `AGENTS.md` & `ADR-005`.
