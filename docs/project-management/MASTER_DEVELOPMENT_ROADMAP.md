# YOG MILK — Master Development Roadmap

This roadmap preserves all completed phases and maps the remaining backend integration, external service wiring, testing, and launch sequence.

---

## Phase-by-Phase Status Summary

| Phase | Activity | Status | Notes |
|---|---|---|---|
| **1** | Planning & Requirement Analysis | `COMPLETED` | Master Plan v2.0, `BUSINESS_RULES.md`, `DECISIONS_LOG.md` |
| **2** | Development Execution & Implementation Planning | `COMPLETED` | `DEVELOPMENT_ROADMAP.md`, `PHASE_6_IMPLEMENTATION_ROADMAP.md` |
| **3** | UI/UX Design & Design System | `COMPLETED` | Stitch assets, `DESIGN_SYSTEM.md`, Flutter `AppTheme`, Admin Tailwind tokens |
| **4** | Frontend Development with Mock Data | `COMPLETED` | 26 Flutter routes + 8 widget test files; 15 Admin routes with mock repos |
| **5** | Backend & Database Implementation | `COMPLETED` | 20 migrations (`20261130000100`–`20261202002000`), 23 tables, 41 RPCs/helpers, 25 triggers, 4 views, 4 storage buckets, `health` Edge Function |
| **6** | Authentication & User Management | `PARTIALLY_COMPLETED` | Admin Supabase Auth + RBAC + Business Settings + Retailer Management (Steps 1–5.1) live; Flutter `supabase_flutter` Phone+OTP, session restore, registration & Realtime status (`YM-019`) live; Admin `STAFF_RBAC` tab & MSG91 SMS Hook (`YM-018`) pending |
| **7** | Product Catalogue & Pricing | `COMPLETED` | DB `categories`/`products`/`product-images`, Admin `/catalog` (`YM-009`), and Flutter read-only live Catalog (`YM-020`) are live |
| **8** | Cart & Order Management | `COMPLETED` | DB `ordering_schedules`, `is_ordering_window_open()`, `place_retailer_order` (`002100` idempotency), Admin `/schedule` (`YM-010`), Admin `/orders` (`YM-011`), and Flutter Cart/COD Checkout/Orders (`YM-021`) are live |
| **9** | Payment Integration | `PARTIALLY_COMPLETED` | DB `payments`, `payment_transactions`, `record_manual_payment`, `register_razorpay_order`, `process_razorpay_payment_event` ready; Admin `/payments` (`YM-013`) is live; Razorpay Edge Functions (`YM-017`) & Flutter Razorpay (`YM-022`) still pending |
| **10** | Delivery Management | `COMPLETED` | DB `deliveries`, `delivery_status_history`, `assign_delivery_driver`, `update_delivery_status`, Admin `/deliveries` (`YM-012A`), and Flutter `DeliveryTrackingScreen` + Realtime (`YM-012B`) are live |
| **11** | Billing & Invoice Generation | `COMPLETED` | DB `invoices`, `invoice_items`, `invoices` bucket, Admin `/invoices` (`YM-014`), and Flutter Retailer Invoices (`YM-015`) are live |
| **12** | Notification System | `COMPLETED` | DB `notifications` & `device_tokens`, `send-push-notification` Edge Function + FCM v1 secrets, Admin `/notifications`, and Flutter FCM/inbox/Realtime (`YM-016`) are live |
| **13** | Analytics, Reports & Business History | `PARTIALLY_COMPLETED` | DB views (`v_admin_dashboard_kpis`, `v_daily_revenue_summary`, `v_top_products_summary`, `v_retailer_360_summary`) & `audit_logs` ready; Admin `/`, `/reports`, `/audit` & Flutter `/purchases` still mock |
| **14** | Integration, Security & Quality Assurance | `IN_PROGRESS` | DB hardening (`5.1`–`5.2.3`, `001400`–`001900`) & Admin Auth acceptance (`6.7c`) done; Admin test runner missing; full E2E QA pending |
| **15** | Production Deployment & Launch | `NOT_STARTED` | Pending live integration, owner secrets/decisions, and production cutover |

---

## Approved Incremental Execution Strategy (Milestones 1–6)

Admin and Flutter are developed incrementally, feature-by-feature, according to backend dependencies so the end-to-end business workflow becomes functional as early as possible:

1. **Milestone 1 — Admin Foundation:** `YM-009` (Admin Catalog & Category Management) -> `YM-010` (Admin Ordering Schedule).
2. **Milestone 2 — Flutter Live Integration (starts immediately after `YM-009` + `YM-010`):** `YM-019` (Flutter Auth & Registration) -> `YM-020` (Flutter Live Catalog & Ordering Schedule).
3. **Milestone 3 — Core Business Operations:** `YM-011` (Admin Order Management) -> `YM-021` (Flutter Cart & Order Management) -> `YM-012` (Admin + Flutter Delivery Management).
4. **Milestone 4 — Financial Operations:** `YM-013` (Admin Payment Management) -> `YM-017` (Razorpay Edge Functions) -> `YM-022` (Flutter Razorpay & Payments) -> `YM-014` (Admin + Flutter Non-GST Billing & Invoices).
5. **Milestone 5 — Complete Business Platform:** `YM-015` (Admin Dashboard, Reports & Audit) -> `YM-018` (FCM & SMS Edge Functions) -> `YM-023` (Flutter Analytics, Localization & Notifications) -> `YM-016` (Admin Settings & Staff RBAC).
6. **Milestone 6 — System QA & Production:** `YM-024` (Full Integration, Security, QA & Production Launch).
