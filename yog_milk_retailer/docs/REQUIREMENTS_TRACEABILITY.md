# Requirements Traceability Matrix — Yog Milk Retailer App

## Status Key
- **Implemented**: Fully implemented in production code with verified test coverage.
- **Partially Implemented**: Implemented in mock engine / UI layer; pending live backend integration.
- **In Progress**: Active engineering task.
- **Pending**: Scheduled for implementation.
- **Blocked**: Waiting on external dependency or credential.

---

## Traceability Table

| Req ID | Client Requirement | Primary Implementation Files | Status | Testing Status | Notes / Backend Dependencies |
|---|---|---|---|---|---|
| **REQ-3.1.1** | Phone Number + OTP Auth (Planned Supabase + MSG91) | `lib/src/features/auth/welcome_screen.dart`<br>`lib/src/features/auth/otp_verification_screen.dart`<br>`lib/src/core/mock_engine/mock_auth_repository.dart`<br>`lib/src/core/mock_engine/auth_controller.dart` | Implemented (Mock Phase 4) | Tested (Unit & Widget) | UI & state flow implemented via `MockAuthRepository` (Google Sign-In removed). Live Supabase Phone Auth + MSG91 Send SMS Hook pending backend phase. |
| **REQ-3.1.2** | Retailer Registration & Profiles | `lib/src/features/auth/retailer_registration_screen.dart`<br>`lib/src/features/account/business_info_screen.dart`<br>`lib/src/core/mock_engine/auth_controller.dart` | Implemented | Tested | Form captures all mandatory business fields including optional email; validated in state and profiles. |
| **REQ-3.1.3** | Account Status Handling (Pending/Hold) | `lib/src/features/auth/approval_pending_screen.dart`<br>`lib/src/features/account/account_on_hold_screen.dart`<br>`lib/src/core/router/app_router.dart` | Implemented | Tested | Routes and holding screens render bilingual status and support triggers. |
| **REQ-3.2.1** | Home Dashboard & Greeting | `lib/src/features/home/home_screen.dart` | Implemented | Tested | Renders personalized greeting, shop name, next run badge. |
| **REQ-3.2.2** | Operational Schedule Gate Display | `lib/src/core/design_system/widgets/operational_gate_banner.dart`<br>`lib/src/features/home/home_screen.dart` | Implemented | Tested | Real-time banner with OPEN/CLOSED status and next opening time. |
| **REQ-3.2.3** | Pending Payment Notice on Home | `lib/src/core/design_system/widgets/pending_payment_alert_card.dart`<br>`lib/src/features/home/home_screen.dart` | Implemented | Tested | Alerts on active overdue COD balance with direct order navigation. |
| **REQ-3.3.1** | Product Taxonomy & Catalogue | `lib/src/features/catalog/catalog_screen.dart`<br>`lib/src/core/mock_engine/seed/mock_products.dart` | Implemented | Tested | Filterable list across 6 dairy categories. |
| **REQ-3.3.2** | Live Product Search & Filter | `lib/src/features/catalog/catalog_screen.dart` | Implemented | Tested | Search by SKU, category, and fat level with empty state fallback. |
| **REQ-3.3.3** | Packaging & Crate Increment Rules | `lib/src/features/catalog/product_detail_screen.dart`<br>`lib/src/core/design_system/widgets/crate_quantity_stepper.dart` | Implemented | Tested | Enforces whole crate units (12/24 pkts) and minimum 1 crate. |
| **REQ-3.3.4** | Server-side Pricing Authority | `lib/src/core/mock_engine/cart_controller.dart`<br>`yog_milk/DATABASE/schema.sql` | Partially Implemented | Tested | Authoritative DB procedure `submit_retailer_order` and catalog pricing authored in `DATABASE/schema.sql`. |
| **REQ-3.4.1** | Multi-item Cart Management | `lib/src/features/cart/cart_screen.dart`<br>`lib/src/core/mock_engine/cart_controller.dart` | Implemented | Tested | Unit/crate conversions, line totals, free delivery logic (>=₹3000). |
| **REQ-3.4.2** | Ordering Window Checkout Gate | `lib/src/features/checkout/checkout_controller.dart`<br>`lib/src/features/checkout/checkout_screen.dart` | Implemented | Tested | Throws `ScheduleClosedException` and blocks order submission when closed. |
| **REQ-3.4.3** | Unpaid Debt Checkout Gate (Rule 4.4) | `lib/src/features/checkout/checkout_controller.dart`<br>`lib/src/features/cart/cart_screen.dart` | Implemented | Tested | Throws `PendingPaymentBlockedException` if active unpaid COD order exists. |
| **REQ-3.5.1** | Quick Add Usual Items | `lib/src/features/catalog/widgets/quick_add_sheet.dart`<br>`lib/src/features/home/home_screen.dart` | Implemented | Tested | Instant crate addition for top frequently purchased SKUs. |
| **REQ-3.5.2** | Reorder Last Order (Immutability) | `lib/src/features/catalog/widgets/reorder_review_sheet.dart` | Implemented | Tested | Re-evaluates live availability and current prices without altering past order. |
| **REQ-3.6.1** | Orders Listing & Filter Tabs | `lib/src/features/orders/orders_list_screen.dart` | Implemented | Tested | Tabs: All, Active, Delivered, Cancelled. |
| **REQ-3.6.2** | Order Details & Decoupled Status | `lib/src/features/orders/order_detail_screen.dart` | Implemented | Tested | Status Triad: Order Status, Payment Status, Delivery Status decoupled. |
| **REQ-3.7.1** | Cash on Delivery (COD) Workflow | `lib/src/features/checkout/checkout_screen.dart`<br>`lib/src/features/payments/payment_history_screen.dart` | Implemented | Tested | Creates order with Payment Status = PENDING; admin confirmation required. |
| **REQ-3.7.2** | Razorpay Online Payment Integration | `lib/src/features/checkout/verifying_payment_screen.dart`<br>`lib/src/features/checkout/payment_failed_screen.dart` | Partially Implemented | Tested (Mock Flow) | UI flow verified with mock verifier. Live Razorpay SDK & backend webhook pending. |
| **REQ-3.8.1** | Delivery Tracking (No GPS Map) | `lib/src/features/orders/delivery_tracking_screen.dart` | Implemented | Tested | Delivery reference `DEL-2026-XXXX`, driver contact, vehicle info, milestone status. |
| **REQ-3.9.1** | Non-GST Commercial Invoices | `lib/src/features/invoices/invoices_list_screen.dart`<br>`lib/src/features/invoices/invoice_detail_screen.dart`<br>`lib/src/features/invoices/invoice_preview_screen.dart` | Implemented | Tested | Strictly Non-GST Farm Bill format; PDF preview and simulated download. |
| **REQ-3.10.1**| Purchase History & Analytics | `lib/src/features/purchases/purchases_screen.dart`<br>`lib/src/features/purchases/purchase_analytics_controller.dart` | Implemented | Tested | Monthly spend chart, lifetime liters, top farm staples, settlement health. |
| **REQ-3.11.1**| Trilingual Regional Localization | `lib/src/core/localization/app_localizations.dart`<br>`lib/src/core/localization/locale_controller.dart` | Implemented | Tested | English, Hindi, and Marathi translation engine with instant switching. |
