# YOG MILK — Master Project Overview

## 1. Project Purpose
**YOG MILK** is a B2B dairy ordering, supply chain operations, and retailer management platform targeting Western India (Maharashtra: Pune, Mumbai, Satara, Kolhapur). Dairy retailers/booth owners purchase bulk milk and dairy products from YOG MILK, while YOG MILK operations, warehouse, dispatch, and accounts teams manage the full lifecycle.

---

## 2. Applications & Repository Structure

| Component | Path | Technology Stack |
|---|---|---|
| **Retailer Android App** | `yog_milk_retailer/` | Flutter, Dart (`^3.11.0`), Riverpod (`^2.6.1`), GoRouter (`^17.5.0`), Material 3, `intl`, `fl_chart`, `shared_preferences`, `flutter_svg`, `cached_network_image` |
| **Admin Web Dashboard** | `yog_milk_admin/` | Next.js `14.2.20`, React `18.3.1`, TypeScript `5.6.3`, Tailwind CSS `3.4.14`, `@supabase/ssr` `0.12.7`, `@supabase/supabase-js` `2.120.0`, Zod `3.23.8`, Recharts, TanStack Table |
| **Centralized Backend** | `supabase/` | Supabase (PostgreSQL 15), Supabase Auth, Supabase Storage (4 buckets), Supabase Realtime, Edge Functions (Deno) |
| **Legacy / Governance Docs** | `DEVELOPMENT/`, `SHARED_DOCUMENTATION/`, `DATABASE/`, `docs/` | `AGENTS.md`, `DECISIONS_LOG.md`, `BUSINESS_RULES.md`, `STATUS_DEFINITIONS.md`, Phase 5 & Phase 6 reports |

---

## 3. Core Architecture & Business Rules

1. **Authoritative Backend Pattern:**
   - Presentation layers talk to typed **Service -> Repository** contracts so mock repositories can be swapped cleanly for Supabase repositories without rewriting UI components.
   - Sensitive state transitions (order placement, driver assignment, delivery updates, COD payment recording, Razorpay webhooks, retailer approval/profile edits, document verification) are executed inside `SECURITY DEFINER` PostgreSQL RPCs with `search_path = ''` and hash-chained `audit_logs`.
2. **Admin-Configurable Ordering Schedule (No Master Toggle):**
   - Ordering opens/closes strictly on `ordering_schedules` (recurring IST hours & weekdays) and `ordering_schedule_exceptions` (calendar closures).
3. **Independent Status Triad:**
   - Every order maintains three independent lifecycles: `order_status`, `payment_status`, and `delivery_status`.
4. **COD & One Pending-Payment Rule (Rule 4.4):**
   - COD orders remain `PENDING` until an authorized admin records collection (`record_manual_payment`).
   - Retailers with any `PENDING` / `PARTIALLY_PAID` non-cancelled order are blocked (`has_pending_payment_block = TRUE`) from placing new orders until settled or cancelled.
5. **Non-GST Commercial Billing (Rule 4.5):**
   - `invoices.is_gst_exempt = TRUE` enforced by `CHECK` constraint; zero GSTIN, HSN/SAC, CGST, SGST, or IGST fields.
6. **Zero Credit Policy (Rule 2.2 / `ADR-002`):**
   - Credit limits, credit wallets, 7-day credit terms, and credit ledgers are permanently excluded from scope.
7. **Trilingual Support:**
   - Retailer app supports English (`en`), Hindi (`hi`), and Marathi (`mr`).
8. **Admin RBAC Roles (`admin_role`):**
   - `SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE`, `DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR`.
