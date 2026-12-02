# YOG MILK — Stage 5B: Feature Relationship Matrix
*Cross-Application Mapping: Retailer App (Flutter) ↔ Admin Dashboard (Next.js) ↔ PostgreSQL/Supabase Backend*
*Date: 30 November 2026*

---

## 1. End-to-End Feature & Data Ownership Matrix

| Domain / Feature | Retailer App Screen(s) | Admin Dashboard Page(s) | Primary DB Table(s) | Owner / Writer | Consumer / Reader | Realtime Sync Needed? |
|---|---|---|---|---|---|---|
| **Phone + OTP Auth** | `WelcomeScreen`, `OtpVerificationScreen` | `/login` (Email/Password for Staff) | `auth.users`, `profiles`, `user_roles` | Supabase Auth + MSG91 Hook | Both Apps | No (Session token) |
| **Retailer Onboarding & KYC** | `RetailerRegistrationScreen`, `ApprovalPendingScreen`, `AccountStatusScreen`, `AccountOnHoldScreen` | `/retailers`, `/retailers/[id]` | `retailers`, `retailer_documents`, `retailer_timeline_events` | Retailer (create), Admin (approve/reject/suspend/hold) | Both Apps | Yes (Retailer watches `approval_status`) |
| **Delivery Addresses** | `AddressManagementScreen`, `CheckoutScreen` | `/retailers/[id]` (Overview) | `retailer_addresses` | Retailer (CRUD) | Both Apps | No |
| **Catalog & Categories** | `CatalogScreen`, `ProductDetailScreen`, `HomeScreen` | `/catalog` | `categories`, `products` | Admin (CRUD, price, stock toggle) | Retailer App, Admin | Optional (availability/price refresh) |
| **Ordering Schedule Gate (Rule 4.1)** | `HomeScreen`, `CartScreen`, `CheckoutScreen`, `MidCheckoutClosedDialog` | `/schedule`, `Header` | `ordering_schedules`, `ordering_schedule_exceptions` | Admin (config & holidays) | Both Apps + DB `place_order` RPC | **YES** (live gate open/close) |
| **Order Placement & Lifecycle** | `CheckoutScreen`, `OrderSuccessScreen`, `OrdersListScreen`, `OrderDetailScreen` | `/orders`, `/`, `/retailers/[id]` | `orders`, `order_items`, `order_status_history` | Retailer (place/cancel), Admin (advance/cancel) | Both Apps | **YES** (live status updates) |
| **Payments & COD Settlement (Rules 4.3, 4.4)** | `CheckoutScreen`, `VerifyingPaymentScreen`, `PaymentFailedScreen`, `PaymentHistoryScreen` | `/payments`, `/retailers/[id]`, `/` | `payments`, `payment_webhook_events` | Razorpay Webhook (Online), Admin (Manual COD) | Both Apps | **YES** (unblocks Rule 4.4) |
| **Simplified Delivery Dispatch (ADR-013)** | `DeliveryTrackingScreen`, `OrderDetailScreen` | `/deliveries`, `/orders`, `/retailers/[id]` | `deliveries`, `delivery_status_history` | Admin (assign driver/phone/van, update status) | Retailer (Driver Name + Phone only), Admin | **YES** (dispatch & delivered alerts) |
| **Non-GST Commercial Billing (Rule 4.5)** | `InvoicesListScreen`, `InvoiceDetailScreen`, `InvoicePreviewScreen` | `/invoices`, `/retailers/[id]` | `invoices`, `invoice_items` + Storage bucket `invoices` | System/DB Trigger on Order + Payment | Both Apps | No |
| **Notifications & Broadcasts** | `NotificationsScreen` | `/notifications`, `NotificationPanel`, `/retailers/[id]` | `notifications` | System Triggers + Admin Broadcast | Recipient User (`recipient_user_id`) | **YES** (in-app inbox + badge) |
| **Analytics & Reports** | `PurchasesScreen` | `/`, `/reports` | `reporting_views` (SQL Views over `orders`, `payments`, `order_items`) | Computed server-side | Retailer (own spend), Admin (platform-wide) | No |
| **Platform Settings & Audit** | `BusinessInfoScreen` (read-only supplier info) | `/settings`, `/audit` | `business_settings`, `audit_logs` | Super Admin (`business_settings`), System Triggers (`audit_logs`) | Admin (`/audit`, `/settings`), Retailer (`BusinessInfoScreen`) | No |

---

## 2. Cross-App Contract Reconciliation Summary

| Entity | Flutter Model | Admin TS Contract | Unified PostgreSQL Table | Resolution Notes |
|---|---|---|---|---|
| Retailer | `RetailerProfileEntity` | `Retailer` | `retailers` | Include `DEACTIVATED` in DB enum; omit legacy `assignedRouteId`/`assignedRouteName` (ADR-013). |
| Address | `DeliveryAddressEntity` | Embedded string | `retailer_addresses` | Normalized 1-to-many table; default address synced to snapshot on order. |
| Category | `CategoryEntity` | `ProductCategory` | `categories` | Include `slug`, `display_order`, `is_visible`, trilingual names. |
| Product | `ProductEntity` | `Product` | `products` | Include `sku`, `unit`, `minimum_quantity`, `quantity_increment`, `stock_in_crates`, `fat_percentage`, `snf_percentage`. |
| Order | `OrderEntity` | `Order` | `orders` | Normalize `payment_method` (`COD`, `ONLINE`); unify `delivery_reference`/`consignmentId` as `delivery_code` on `deliveries`. |
| Order Item | `OrderItemEntity` | `OrderItem` | `order_items` | Immutable snapshot of `product_name`, `pack_size`, `unit_price`, `quantity`, `crate_count`, `line_total`. |
| Payment | `PaymentTransactionEntity` | `PaymentRecord` | `payments` | Support `COD`, `ONLINE`, `UPI`, `BANK_TRANSFER`; unify `PARTIALLY_PAID`. |
| Delivery | Embedded fields on `OrderEntity` | `DeliveryConsignment` | `deliveries` | 1-to-1 with `orders`; stores `driver_name`, `driver_phone`, `common_van_info` (ADR-013). |
| Invoice | `CommercialInvoiceEntity` | `CommercialInvoice` | `invoices` + `invoice_items` | Non-GST only; immutable item snapshots; `ISSUED`, `PAID`, `VOIDED`/`CANCELLED`. |
| Schedule | `OrderingSchedule` | `OrderingScheduleConfig` | `ordering_schedules` + `ordering_schedule_exceptions` | Timezone `Asia/Kolkata`, per-day open/close + exception dates. |
| Notification | `NotificationEntity` | `AdminNotification` | `notifications` | Trilingual support (`title_en/hi/mr`, `body_en/hi/mr`) + `category` + `priority`. |
| Audit Log | *(none)* | `AuditLogEntry` | `audit_logs` | Append-only table with `tamper_seal_hash` and `before_state`/`after_state`. |
