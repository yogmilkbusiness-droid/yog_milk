# YOG MILK — Master Development Plan

**Last Updated:** 2026-12-03 (Phase 1 `P1-01`–`P1-07` Complete — [YM-009](file:///d:/FreeLancing/YOG%20milk/YOG_MILK/docs/audits/YM-009_PHASE_1_COMPLETION_REPORT.md))  
**Target Development Project:** `yog-milk-development` (`vnojbpbldezaxiszzgpc`)

---

## A. Current Project Overview
- **Flutter (`yog_milk_retailer/`):** Auth, Catalog, Schedule, Orders, Deliveries, Invoices, Notifications, Payments (`PaymentNotifier` + `PurchaseAnalyticsController`), and Addresses (`AddressNotifier` + atomic `set_default_retailer_address` RPC) are wired to Supabase when `--dart-define=SUPABASE_URL` & `SUPABASE_ANON_KEY` are supplied. Online Razorpay checkout remains blocked until Phase 3.
- **Admin (`yog_milk_admin/`):** Auth/RBAC and all operational modules (`/`, `/retailers`, `/retailers/[id]`, `/catalog`, `/orders`, `/payments`, `/deliveries`, `/invoices`, `/notifications`, `/reports`, `/audit`, `/schedule`, `/settings`, `Sidebar` badges, `Header` `⌘K` search, and `NotificationPanel`) are wired to Supabase with zero `@/lib/mock/*` imports in live pages/components.
- **Supabase (`supabase/`):** 24/24 migrations applied, 24 RLS-enabled tables, 4 `security_invoker` views, 43 functions, 4 Storage buckets, 6 Realtime tables, `health` and `send-push-notification` Edge Functions.
- **External Services:** **MSG91** (`NOT IMPLEMENTED`), **Razorpay** (`PARTIALLY IMPLEMENTED` — DB RPCs exist, Edge Functions missing), **FCM** (`IMPLEMENTED — NOT RUNTIME VERIFIED ON DEVICE`, `0` device tokens).

## B. Completed & Practically Verified Work
- `20261130000100`–`20261203000100`: Schema, RLS, triggers, reporting views, and immediate retailer activation migration applied.
- **24-Table & Storage Security Validation (`2026-12-03`):** Rolled-back `SET LOCAL ROLE anon` / `authenticated` tests on `vnojbpbldezaxiszzgpc` verified `anon` denial, cross-retailer isolation across all 24 tables + `storage.objects`, `retailer_addresses` ownership, `register_device_token` anti-takeover, admin/`service_role` RPC denial, and `SUSPENDED` blocking.
- Admin `/invoices` (`YM-014`): Interactive browser QA, PDF generation, Storage upload, and signed URLs verified.
- Database-to-Edge-Function webhook (`send_push_on_notification_insert` -> `send-push-notification`): Verified `HTTP 200` via `net._http_response` and Edge Function logs.

## C. Security Corrections & Technical Constraints Identified for Remaining Phases
1. **FCM Webhook Secret in Trigger DDL (`[P2]` — Fix in Phase 2/5):** Native Dashboard `supabase_functions.http_request` stores `x-webhook-secret` in `pg_trigger` and DDL audit logs. Plan: rotate `NOTIFICATION_WEBHOOK_SECRET` into Supabase Vault and use a `SECURITY DEFINER` Vault-backed `net.http_post` trigger (or internal auth) before production.
2. **`retailer_addresses` Default Uniqueness (`[P1]` — Resolved):** `uq_retailer_default_address` enforces at most one `is_default = true` per `retailer_id`; `20261203000200_set_default_retailer_address_rpc.sql` (`set_default_retailer_address`) is applied to `vnojbpbldezaxiszzgpc` and wired into `SupabaseAddressRepository.setDefault()`.
3. **Admin Staff Creation Constraint (`[P2]` — Phase 1 `P1-04`):** `SUPER_ADMIN` can manage existing `user_roles` rows via RLS (`user_roles_manage_super_admin`), but creating new `auth.users` accounts requires a `service_role` Edge Function (never expose `service_role` in Next.js).
4. **Prototype / Debug Controls (`P1-07`):** Gate `_buildPrototypeSimulationDesk` behind `kDebugMode && !SupabaseBootstrap.isInitialized` (or remove from live mode) rather than breaking unit tests.

## D. Development Phases & Dependency Graph
```
Phase 0 (Two-Pass Audit, 24-Table Security Validation & Plan) ──► COMPLETE
   │
   ▼
Phase 1 (Complete Supabase Integration: Eliminate all Mock/Hardcoded runtime modules)
   ├── P1-01: Extract downloadCsvFile/downloadTextFile from @/lib/mock/store-sync -> lib/utils/export.ts
   ├── P1-02: Connect Admin Dashboard (/), Widgets, Sidebar badges, Header Search & NotificationPanel to Supabase
   ├── P1-03: Connect Admin /reports & /audit to v_* views & public.audit_logs (+ verify_audit_log_chain)
   ├── P1-04: Connect Admin /settings Staff & RBAC tab to public.user_roles + profiles (SUPER_ADMIN role/status edits)
   ├── P1-05: Connect Flutter PaymentNotifier & PurchaseAnalyticsController to payments & payment_transactions
   ├── P1-06: Connect Flutter AddressNotifier to public.retailer_addresses (handling uq_retailer_default_address)
   └── P1-07: Clean up Flutter PENDING_APPROVAL copy, hardcoded tradeLicense, and gate prototype test desk
   │
   ▼
Phase 2 (MSG91 Phone OTP + Genuine Supabase Auth Session + Live FCM Device QA + Vault Webhook Hardening)
   ├── P2-01: Implement send-sms-msg91 Edge Function / Send SMS Auth Hook + rate limiting
   ├── P2-02: Enable Phone Auth on yog-milk-development & verify live OTP login/signup on Android
   ├── P2-03: Complete physical-device device_tokens registration & foreground/background/terminated FCM QA
   └── P2-04: Rotate NOTIFICATION_WEBHOOK_SECRET into Supabase Vault (remove plaintext secret from trigger DDL)
   │
   ▼
Phase 3 (Razorpay Payment Integration & Hardening)
   ├── P3-01: Implement create-razorpay-order Edge Function (server-side amount, register_razorpay_order RPC)
   ├── P3-02: Implement razorpay-webhook Edge Function (HMAC-SHA256, integer paise, process_razorpay_payment_event)
   └── P3-03: Integrate Flutter Razorpay checkout SDK + live payment verification, failure/retry & reconciliation
   │
   ▼
Phase 4 (Complete System Testing: Functional, Integration, Security, Concurrency, Reliability, Notifications)
   └── P4-01: Execute full E2E QA suite & publish docs/qa/YM-007_COMPLETE_SYSTEM_TEST_REPORT.md
   │
   ▼
Phase 5 (Production Environment Setup, Deployment & Controlled Launch)
   └── P5-01: Provision production Supabase, MSG91, Razorpay, FCM, Admin hosting & signed Flutter release APK/AAB
```

## E. Phase 1 Detailed Task Register
| Task | Description | Target Files | DB Objects | Dependencies | Status |
|---|---|---|---|---|---|
| `P1-01` | Extract CSV/text export helpers out of `lib/mock/store-sync` | `yog_milk_admin/lib/utils/export.ts` + 6 dashboard pages | None | Phase 0 | COMPLETE |
| `P1-02` | Wire Admin `/`, Dashboard widgets, `Sidebar`, `Header` `⌘K`, `NotificationPanel` to Supabase; remove `"pending approval"` copy | `app/(dashboard)/page.tsx`, `dashboard-repository.ts`, `components/features/dashboard/*`, `Sidebar.tsx`, `Header.tsx`, `NotificationPanel.tsx` | `orders`, `deliveries`, `retailers`, `notifications`, `audit_logs`, `business_settings`, `payments`, `products`, `invoices` | `P1-01` | COMPLETE |
| `P1-03` | Wire Admin `/reports` and `/audit` to live views & `audit_logs` | `app/(dashboard)/reports/page.tsx`, `app/(dashboard)/audit/page.tsx`, `reports-repository.ts`, `audit-repository.ts` | `orders`, `v_daily_revenue_summary`, `v_top_products_summary`, `v_retailer_360_summary`, `audit_logs`, `verify_audit_log_chain()` | `P1-01` | COMPLETE |
| `P1-04` | Wire Admin `/settings` Staff & RBAC tab to `user_roles` + `profiles` | `app/(dashboard)/settings/page.tsx`, `staff-repository.ts` | `user_roles`, `profiles` | `P1-01` | COMPLETE |
| `P1-05` | Connect Flutter `PaymentNotifier` to live `payments` & `payment_transactions` | `supabase_payment_repository.dart`, `payment_controller.dart`, `payment_history_screen.dart`, `payment_detail_sheet.dart` | `payments`, `payment_transactions` (`SELECT` RLS) | Phase 0 | COMPLETE |
| `P1-06` | Connect Flutter `AddressNotifier` to `retailer_addresses` | `supabase_address_repository.dart`, `address_controller.dart` | `retailer_addresses` (`retailer_addresses_own_all`, `uq_retailer_default_address`) | Phase 0 | COMPLETE |
| `P1-07` | Clean up Flutter `PENDING_APPROVAL` copy, hardcoded `tradeLicense`, gate prototype test desk, add release guard | `retailer_registration_screen.dart`, `business_info_screen.dart`, `home_screen.dart`, `supabase_config.dart` | None | Phase 0 | COMPLETE |

## F. Current Milestone & Completion Criteria
- **Current Phase:** **Phase 2 In Progress (`P2-04` Complete; `P2-01`–`P2-03` Ready for Live Credentials & Device QA)** — `send-sms-msg91` + persistent DB dedup/rate-limit RPC deployed, `P2-04` Vault-backed webhook verified (`HTTP 200`), and readiness review recorded in [YM-017_PHASE_2_READINESS_REPORT.md](file:///d:/FreeLancing/YOG%20milk/YOG_MILK/docs/audits/YM-017_PHASE_2_READINESS_REPORT.md). Awaiting MSG91 credentials, Dashboard Phone Auth/Hook setup, and physical Android testing before closing Phase 2.
