# YOG MILK — Admin Web Dashboard Integration Plan (`ADMIN_INTEGRATION_PLAN.md`)
*Date: 1 December 2026 | Target: `yog_milk_admin` (Zero UI Redesign)*

---

## 1. Architecture Strategy
Replace in-memory `lib/mock/*` calls behind `lib/contracts/*` with Supabase `@supabase/ssr` + `@supabase/supabase-js` repositories, authenticating staff via Supabase Email/Password Auth and verifying `public.user_roles` (`SUPER_ADMIN`, `DISPATCH_COORDINATOR`, `ACCOUNTS_EXECUTIVE`, `WAREHOUSE_SUPERVISOR`).

## 2. Package Additions (`package.json`)
- `@supabase/supabase-js`
- `@supabase/ssr`

## 3. Admin Desk Wiring Map

| Admin Desk | Supabase Tables / Views / RPCs |
|---|---|
| `/login` | `supabase.auth.signInWithPassword` + `user_roles` check |
| `/` (Dashboard) | `v_admin_dashboard_kpis`, `v_daily_revenue_summary`, recent `orders`, Realtime updates |
| `/retailers` & `/retailers/[id]` | `retailers`, `v_retailer_360_summary`, `retailer_documents`, `retailer_timeline_events`, `admin_update_retailer_status()`, `admin_verify_retailer_document()` |
| `/catalog` | `categories` & `products` CRUD + `product-images` Storage bucket upload |
| `/schedule` | `ordering_schedules` & `ordering_schedule_exceptions` CRUD |
| `/orders` | `orders`, `order_items`, `order_status_history`, `admin_advance_order_status()`, `cancel_order_atomic()` |
| `/deliveries` | `deliveries`, `delivery_status_history`, `assign_delivery_driver()`, `update_delivery_status()` (Driver Name + Phone + Common Van Info only) |
| `/payments` | `payments`, `payment_transactions`, `record_manual_payment()`, `record_payment_refund()` |
| `/invoices` | `invoices`, `invoice_items` + private `invoices` bucket signed URLs |
| `/notifications` | `notifications` (`INSERT` broadcast/targeted, `mark_notification_read()`) |
| `/reports` | `v_daily_revenue_summary`, `v_top_products_summary`, `v_retailer_360_summary` |
| `/audit` | `audit_logs` (`SELECT` only) + `verify_audit_log_chain()` (`SUPER_ADMIN`) |
| `/settings` | `business_settings` (`UPDATE` `SUPER_ADMIN` only) + `user_roles` |

---

## 4. Admin Authentication and Initial Administrator Provisioning

### 4.1 Implementation Status in `yog_milk_admin`
- **Implemented:** None (no live Supabase client or auth middleware).
- **Partially Implemented:**
  - `app/login/page.tsx`: Has Stitch-styled Sign In form and Denied view, but uses mock state (`useAdminAuth`), preset credentials (`ops.fleet@yogmilk.com`), and role quick-pick buttons.
  - `components/auth/AuthContext.tsx`: Holds `isAuthenticated` (defaults `true`) in `localStorage` and mock roles (`OPERATIONS_MANAGER`, `WAREHOUSE_DISPATCHER`) that **mismatch** the DB `admin_role` enum (`DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR`).
  - `app/(dashboard)/settings/page.tsx`: Uses DB-aligned `AdminRole` from `lib/contracts/settings.ts`, but has no Change Password UI.
- **Not Implemented:** `@supabase/ssr` client/server/middleware helpers, live `signInWithPassword`, `user_roles` (`is_active = TRUE`) verification, `/reset-password` route, Change Password form in `/settings`, and removal of mock role-switching in production mode.

### 4.2 Required Admin Auth Changes
1. **Explicit Role Mapping & Permission Gap Resolution (Must Align to DB `admin_role` Enum):**
   - `lib/contracts/settings.ts` and `app/(dashboard)/settings/page.tsx` already use the canonical DB enum (`SUPER_ADMIN`, `DISPATCH_COORDINATOR`, `ACCOUNTS_EXECUTIVE`, `WAREHOUSE_SUPERVISOR`).
   - Legacy mock roles in `lib/mock/admin-auth.ts` and `AuthContext.tsx` must be retired/mapped without privilege escalation:
     - `OPERATIONS_MANAGER` → **Retire** (do **not** map to `SUPER_ADMIN`); reassign fleet/ops duties to `DISPATCH_COORDINATOR` (or `WAREHOUSE_SUPERVISOR`).
     - `WAREHOUSE_DISPATCHER` → **Retire**; map to `DISPATCH_COORDINATOR` (route/driver dispatch) or `WAREHOUSE_SUPERVISOR` (cold-room/catalog intake).
   - **Approved RBAC Matrix (Aligned Between Admin UI & `20261201001400_phase_6_admin_rbac_alignment.sql`):**
     - `SUPER_ADMIN`: Full access (including `user_roles`, `business_settings`, `verify_audit_log_chain()`).
     - `ACCOUNTS_EXECUTIVE`: Retailer approval (`admin_update_retailer_status`), document verification (`admin_verify_retailer_document`, `retailer-documents`), payments/refunds (`record_manual_payment`, `record_payment_refund`, `payment-receipts`), billing/invoices, financial reports.
     - `DISPATCH_COORDINATOR`: Order preparation/dispatch (`admin_advance_order_status`), delivery driver assignment (`assign_delivery_driver`), delivery tracking (`update_delivery_status`), and ordering schedule management (`ordering_schedules`, `ordering_schedule_exceptions`).
     - `WAREHOUSE_SUPERVISOR`: Product/category management (`categories`, `products`, `product-images`), warehouse order preparation (`admin_advance_order_status`), and warehouse delivery handover (`update_delivery_status` for `ASSIGNED -> PICKED_UP` only). **No** `assign_delivery_driver` access.
     - Note: `settings/page.tsx` and `admin-settings-repo.ts` permission flags (`canManageRetailers`, `canManageSchedule`, etc.) must be updated in Stage 6.7 to match this approved matrix.
2. **Next.js SSR Middleware (`middleware.ts`) — UX Layer Only:**
   - Refresh Supabase Auth session cookies via `@supabase/ssr` (`createServerClient`).
   - Protect all `(dashboard)` routes; redirect unauthenticated users to `/login`.
   - Query `public.user_roles` (`is_active = TRUE`) for the authenticated user; if missing or inactive, sign out and redirect to `/login?error=unauthorized`. (PostgreSQL RLS & RPCs remain the authoritative enforcement boundary.)
3. **Login Page (`/login`):**
   - Email + password inputs with **password visibility toggle** (eye icon), Zod validation, loading spinner/disabled submit state, and clear inline error banner (`Invalid email or password`, `Access denied: inactive or non-admin account`).
   - Remove hardcoded demo credentials and mock role-switcher from production auth flow.
   - Add `"Forgot password?"` inline modal/panel calling `supabase.auth.resetPasswordForEmail(email, { redirectTo: '${NEXT_PUBLIC_SITE_URL}/reset-password' })` with generic confirmation message.
   - Persistent session via `@supabase/ssr` cookies (`SameSite=Lax`, `Secure` on HTTPS; non-`HttpOnly` by default in `@supabase/ssr` so `createBrowserClient` and `createServerClient` stay synced) and real `supabase.auth.signOut()` on logout.
4. **Password Recovery Page (`/reset-password`):**
   - Handles Supabase recovery callback (`exchangeCodeForSession` / `PASSWORD_RECOVERY` auth state), enforces strong password rules + confirmation match, calls `supabase.auth.updateUser({ password })`, logs audit event, and redirects to `/login`.
5. **Change Password UI (`/settings` → Account Security Section):**
   - Form fields: `Current Password`, `New Password`, `Confirm New Password` (each with visibility toggle).
   - Verifies `Current Password` via `supabase.auth.signInWithPassword({ email, password: currentPassword })` before calling `supabase.auth.updateUser({ password: newPassword })`.
   - Surfaces clear success toast and inline validation/re-auth errors.
