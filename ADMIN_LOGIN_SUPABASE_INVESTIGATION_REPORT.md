# YOG MILK — Admin Panel Login & Supabase Integration Investigation Report

**Report File:** [ADMIN_LOGIN_SUPABASE_INVESTIGATION_REPORT.md](file:///d:/YogMilk/yog_milk_customer/ADMIN_LOGIN_SUPABASE_INVESTIGATION_REPORT.md)  
**Target Application:** [yog_milk_admin](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin) (Next.js `14.2.20`, `@supabase/ssr` `0.12.7`, `@supabase/supabase-js` `2.120.0`)  
**Target Supabase Project Configured Locally:** `yog-milk-development` (`vnojbpbldezaxiszzgpc` — `https://vnojbpbldezaxiszzgpc.supabase.co`)  
**Investigation Mode:** Strictly Read-Only Inspection & Non-Destructive Diagnostics (Zero files/configs/DB records modified)

---

## Executive Summary

- **Supabase Auth, Next.js SSR session middleware, RBAC verification, `.env.local` loading, `.next` build env inlining, and all 13 Admin dashboard data repositories are fully wired to live Supabase** (`vnojbpbldezaxiszzgpc`). Zero mock repositories are active in runtime Admin pages, and `git diff` confirms zero changes to any login, middleware, Supabase client, or RBAC files since Stage 6.7c acceptance (`789c7fd` -> `HEAD` `e005ef3`).
- **Exact Failure Point Confirmed:** Login fails inside **Step 2 (`supabase.auth.signInWithPassword`)** when Next.js browser client sends `POST https://vnojbpbldezaxiszzgpc.supabase.co/auth/v1/token?grant_type=password`. Supabase GoTrue (`v2.199.0`) accepts the request and API key, checks the email/password against `auth.users` on project `vnojbpbldezaxiszzgpc`, and rejects the credentials with **`HTTP 400` (`error_code: "invalid_credentials"`, `"Invalid login credentials"`)** *before* `verifyActiveAdminSession`, `middleware.ts`, or `public.user_roles` / `public.profiles` RLS checks are ever reached.
- **Confirmed vs. External Root Cause Why It Works on Your Friend's Laptop:**
  - **Code & local API-key health are ruled out as the blocker on this laptop:** `.env.local` connects cleanly to `vnojbpbldezaxiszzgpc`, and safe diagnostic probes proved the configured `sb_publishable_...` key passes Supabase's API Gateway (reaching GoTrue and PostgreSQL `anon` role without `401 Invalid API key`).
  - **Primary Root Cause (Requires cross-laptop comparison):** `yog_milk_admin/.env.local` is gitignored (`LastWriteTime: 13-12-2026 14:03:58`) and is local to each machine. If your friend's laptop points `.env.local` to a **different Supabase project** (or local Supabase) where those credentials exist, or if the password/account status in `vnojbpbldezaxiszzgpc` (`auth.users`) differs from what is being entered on this laptop (including unmasked/different GoTrue errors hidden behind `app/login/page.tsx` line 94), GoTrue returns `"Invalid login credentials"` here while succeeding on the friend's machine.
  - **Important Secondary Code Finding:** [app/login/page.tsx](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/app/login/page.tsx#L93-L97) discards the exact `signInError.message` / `code` / `status` returned by Supabase Auth and unconditionally displays `"Invalid email or password."` in the UI banner—masking whether GoTrue returned `invalid_credentials`, `email_not_confirmed`, `user_banned`, or `over_request_rate_limit` (while DevTools Network shows GoTrue's raw JSON `"Invalid login credentials"`).

---

## 1. What Is Working Correctly

1. **Local Environment Loading & Compiled Bundle Alignment:**
   - [yog_milk_admin/.env.local](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/.env.local) exists (`272` bytes, UTF-8 without BOM, zero surrounding spaces or quotes) and defines `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`, `NEXT_PUBLIC_SUPABASE_ANON_KEY`, and `NEXT_PUBLIC_SITE_URL`.
   - Zero Windows `Process`, `User`, or `Machine` environment variable overrides exist for `SUPABASE*` or `NEXT_PUBLIC_*`.
   - Compiled artifacts in `.next/static/chunks/app/login/page.js`, `.next/server/app/login/page.js`, and `.next/server/middleware.js` embed the exact `https://vnojbpbldezaxiszzgpc.supabase.co` URL and `sb_publishable_...` key from `.env.local` (no stale `.next` build mismatch).
2. **Supabase Cloud Connectivity & Gateway Key Acceptance (Verified via Read-Only Probes):**
   - `GET /auth/v1/health` -> `HTTP 200` (`{"version":"v2.199.0","name":"GoTrue",...}`).
   - `GET /auth/v1/settings` -> `HTTP 200` (`external.email = true`, `disable_signup = false`, `mailer_autoconfirm = false`).
   - `POST /rest/v1/rpc/get_public_business_info` with `.env.local`'s `sb_publishable_...` key -> `HTTP 401` (`42501: permission denied for function get_public_business_info`), confirming the API key passes Supabase's API Gateway and reaches PostgreSQL cleanly under the `anon` role.
   - Diagnostic `@supabase/ssr` `createBrowserClient(...).auth.signInWithPassword(...)` with a non-existent probe address (`diagnostic-nonexistent-check@example.invalid`) -> `HTTP 400`, `code: "invalid_credentials"`, `message: "Invalid login credentials"`.
   - Contrast probe with a deliberately malformed key (`sb_publishable_invalid_probe_key`) -> `HTTP 401`, `message: "Invalid API key"`. This proves `.env.local`'s key is valid for `vnojbpbldezaxiszzgpc`.
3. **Authentication, Session & RBAC Architecture:**
   - [app/login/page.tsx](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/app/login/page.tsx), [app/reset-password/page.tsx](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/app/reset-password/page.tsx), [middleware.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/middleware.ts), [app/(dashboard)/layout.tsx](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/app/(dashboard)/layout.tsx), [lib/auth/admin-rbac.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/auth/admin-rbac.ts), and [components/auth/AuthContext.tsx](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/components/auth/AuthContext.tsx) consistently verify sessions via `supabase.auth.getUser()` (never trusting unverified cookies alone) and check `public.user_roles` (`is_active = true` + approved role) and `public.profiles`.
   - Legacy mock auth ([lib/mock/admin-auth.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/mock/admin-auth.ts)) is retired to a type-only export; zero mock presets or auto-login flags remain.
4. **Database Schema, Grants, RLS Policies & Admin Repository Parity:**
   - All 13 operational Admin dashboard desks load from live `Supabase*Repository` classes. Zero dashboard pages or runtime components import `@/lib/mock/*`.
   - Every table, reporting view, storage bucket, and RPC name/parameter signature called across all 13 files in `yog_milk_admin/lib/repositories/` matches the PostgreSQL migrations (`20261130000100` through `20261203000400`).
   - Git working tree is clean for all tracked files (`e005ef3` on `main`, identical to `origin/main`).
   - `DATABASE/schema.sql` remains `0` bytes.

---

## 2. What Is Not Working / Gaps Observed

1. **Login Failing with Invalid Credentials on This Laptop (`"Invalid login credentials"` / `"Invalid email or password."`):**
   - Submitting the credentials in the local Admin Console results in GoTrue `HTTP 400` (`invalid_credentials` / `"Invalid login credentials"`), preventing login.
2. **Error Masking in Login UI (`app/login/page.tsx` lines 93–97):**
   - Any error returned by `supabase.auth.signInWithPassword(...)` is caught by `if (signInError)` and flattened into `"Invalid email or password."`, hiding the true `signInError.code` / `signInError.message` (e.g., distinguishing `invalid_credentials` from `email_not_confirmed`, `user_banned`, or rate-limiting) from the UI banner.
3. **Uninspectable Live `auth.users` / `user_roles` Data from Workspace:**
   - Neither `SUPABASE_SERVICE_ROLE_KEY`, an authenticated Supabase CLI session (`supabase` CLI is not installed on PATH), nor a Supabase MCP connection exists in this environment, so live rows in `auth.users`, `public.profiles`, and `public.user_roles` on `vnojbpbldezaxiszzgpc` cannot be queried read-only from this workstation without credentials.
4. **Incomplete Auth Audit Events vs. Acceptance Criteria (`AC-2.2`, `AC-5.3`, `AC-6.2`):**
   - [ADMIN_AUTHENTICATION_ACCEPTANCE_CRITERIA.md](file:///d:/YogMilk/yog_milk_customer/docs/phase-6-backend-integration/ADMIN_AUTHENTICATION_ACCEPTANCE_CRITERIA.md) specifies logging `ADMIN_LOGIN_FAILED`, `ADMIN_PASSWORD_CHANGED`, and `ADMIN_PASSWORD_RESET_COMPLETED` to `audit_logs`, but no RPC or server route exists to record those client-auth events (`write_audit_log` is properly revoked from `authenticated`).
5. **Minor Environment Key Fallback & Partial Admin Desk Features:**
   - `lib/supabase/client.ts`, `lib/supabase/server.ts`, and `middleware.ts` require `NEXT_PUBLIC_SUPABASE_ANON_KEY` strictly and do not fall back to `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`. (Currently harmless on this laptop because `.env.local` sets both identically, but breaks if another setup provides only `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`.)
   - `record_payment_refund` RPC is defined in PostgreSQL (`SUPER_ADMIN` / `ACCOUNTS_EXECUTIVE`) but not exposed in [payments-repository.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/repositories/payments-repository.ts).
   - [SupabaseNotificationsRepository](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/repositories/notifications-repository.ts) writes directly to `notifications` where RLS (`notifications_insert_admin`) permits any `is_admin_staff()`, whereas [admin-rbac.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/auth/admin-rbac.ts#L54-L55) limits `canBroadcastNotifications` in the UI to `SUPER_ADMIN` and `DISPATCH_COORDINATOR`.

---

## 3. Supabase Integration Status

| Area | Status | Evidence |
|---|---|---|
| **Client SDK (`Browser`)** | **INTEGRATED** | [lib/supabase/client.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/supabase/client.ts) (`@supabase/ssr` `createBrowserClient`) |
| **Server SDK (`SSR / Layout`)** | **INTEGRATED** | [lib/supabase/server.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/supabase/server.ts) (`@supabase/ssr` `createServerClient` + Next.js `cookies()`) |
| **Route Guard (`Middleware`)** | **INTEGRATED** | [middleware.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/middleware.ts) (`getUser()` + `user_roles` query + cookie forwarding) |
| **Realtime Channels** | **INTEGRATED** | [lib/supabase/realtime.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/supabase/realtime.ts) + Postgres Changes subscriptions in `dashboard`, `orders`, `deliveries`, `payments`, `invoices`, `notifications` repos |
| **Environment Configuration** | **CONFIGURED** | [yog_milk_admin/.env.local](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/.env.local) points to `https://vnojbpbldezaxiszzgpc.supabase.co` (`yog-milk-development`) |
| **Publishable/Anon Key Format** | **WORKING (with naming caveat)** | Both `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` and `NEXT_PUBLIC_SUPABASE_ANON_KEY` hold the same 46-char `sb_publishable_...` key (`SHA-256[0..12]: 0857D8BEE452`), verified accepted by GoTrue & PostgREST on `vnojbpbldezaxiszzgpc` |
| **Mock Auth / Mock Data** | **RETIRED** | Zero active pages or services import `@/lib/mock/*`; `lib/mock/admin-auth.ts` only re-exports `AdminRole` |

---

## 4. Authentication and Database Integration Status

### 4.1 Auth Configuration & RBAC Schema Linkage
- **`auth.users` -> `public.profiles` -> `public.user_roles` Chain** ([20261130000100_initial_schema.sql](file:///d:/YogMilk/yog_milk_customer/supabase/migrations/20261130000100_initial_schema.sql#L124-L142)):
  - `public.profiles.id` is a `UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE`.
  - `public.user_roles.user_id` is `UUID NOT NULL UNIQUE REFERENCES public.profiles(id) ON DELETE CASCADE`, with `role` enum (`SUPER_ADMIN`, `DISPATCH_COORDINATOR`, `ACCOUNTS_EXECUTIVE`, `WAREHOUSE_SUPERVISOR`) and `is_active BOOLEAN NOT NULL DEFAULT TRUE`.
- **PostgreSQL Security Helpers** ([20261130000300_functions_and_triggers.sql](file:///d:/YogMilk/yog_milk_customer/supabase/migrations/20261130000300_functions_and_triggers.sql#L112-L136)):
  - `public.is_admin_staff()` and `public.has_admin_role(p_roles)` run as `SECURITY DEFINER` with `SET search_path = ''`, checking `public.user_roles WHERE user_id = auth.uid() AND is_active = TRUE`.
- **RLS Policies & Grants (`anon` vs `authenticated`)** ([20261130000400_rls_policies.sql](file:///d:/YogMilk/yog_milk_customer/supabase/migrations/20261130000400_rls_policies.sql#L39-L65), [20261201001200_phase_5_2_3_table_grants.sql](file:///d:/YogMilk/yog_milk_customer/supabase/migrations/20261201001200_phase_5_2_3_table_grants.sql)):
  - `anon` has **zero** privileges on all `public` tables/sequences (verified live: querying `user_roles` or `products` unauthenticated returns `42501 permission denied`).
  - Once authenticated, `profiles_select_own_or_admin` and `user_roles_select_own_or_super_admin` allow an admin user to read their own `profiles` and `user_roles` row cleanly during `middleware.ts` and `verifyActiveAdminSession`.
  - Because `user_roles.user_id` has a `UNIQUE` constraint, `.maybeSingle()` in `middleware.ts` (line 74) and `admin-rbac.ts` (line 99) cannot fail due to duplicate role rows.
- **Documented Admin Accounts in `vnojbpbldezaxiszzgpc` (`yog-milk-development`):**
  - Per [YM-014_REMAINING_QA_PREPARATION.md](file:///d:/YogMilk/yog_milk_customer/docs/audits/YM-014_REMAINING_QA_PREPARATION.md#L11-L28) & [YM-014_FINAL_QA_ACCEPTANCE_REPORT.md](file:///d:/YogMilk/yog_milk_customer/docs/audits/YM-014_FINAL_QA_ACCEPTANCE_REPORT.md#L16-L22), as of `2026-12-02`:
    - `Aman Surywanshi` (`7ed97adc-b1f7-4d73-8e92-9caa76c8b086`) — active `SUPER_ADMIN` with `profiles.email` populated (verified logging in during Stage 6.7c on `2026-12-01`).
    - `Conc Admin` (`f2222222-2222-2222-2222-222222222222`) — concurrency test fixture (`profiles.email` is `NULL`, cannot log in via email/password).
    - `ACCOUNTS_EXECUTIVE`, `DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR` accounts had **not** been provisioned in `vnojbpbldezaxiszzgpc`.
  - **Note on Auth-to-DB Linkage Verification:** Live rows inside `auth.users`, `public.profiles`, and `public.user_roles` could not be inspected directly from this workstation because no `service_role` credential or Supabase CLI auth session is stored locally (by security design).

### 4.2 Module-by-Module Database Integration Matrix

| Admin Module / Page | Repository Class | Tables / Views / Storage Used | RPCs Used | Status |
|---|---|---|---|---|
| **Login & Recovery** (`/login`, `/reset-password`) | Direct `@supabase/ssr` + [admin-rbac.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/auth/admin-rbac.ts) | `user_roles`, `profiles` | None | **LIVE** (Failing at `signInWithPassword` on local run) |
| **Dashboard** (`/`) | [dashboard-repository.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/repositories/dashboard-repository.ts) | `orders`, `retailers`, `deliveries`, `business_settings`, `audit_logs`, `payments`, `products`, `invoices` | None | **LIVE** |
| **Orders** (`/orders`) | [orders-repository.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/repositories/orders-repository.ts) | `orders`, `retailers` | `admin_advance_order_status`, `cancel_order_atomic` | **LIVE** |
| **Payments** (`/payments`) | [payments-repository.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/repositories/payments-repository.ts) | `payments`, `payment_transactions`, `retailers`, `orders` | `record_manual_payment` (`record_payment_refund` not wired) | **LIVE** |
| **Deliveries** (`/deliveries`) | [deliveries-repository.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/repositories/deliveries-repository.ts) | `deliveries`, `delivery_status_history`, `orders`, `retailers` | `assign_delivery_driver`, `update_delivery_status` | **LIVE** |
| **Retailers 360°** (`/retailers`, `/retailers/[id]`) | [retailers-repository.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/repositories/retailers-repository.ts) | `retailers`, `v_retailer_360_summary`, `retailer_addresses`, `retailer_documents`, `retailer_timeline_events`, `orders`, `payments`, `invoices`, `deliveries`, bucket `retailer-documents` | `admin_update_retailer_status`, `admin_verify_retailer_document`, `admin_update_retailer_profile` | **LIVE** |
| **Catalog** (`/catalog`) | [catalog-repository.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/repositories/catalog-repository.ts) | `categories`, `products`, bucket `product-images` | None | **LIVE** |
| **Invoices** (`/invoices`) | [invoices-repository.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/repositories/invoices-repository.ts) | `invoices`, `orders`, `retailers`, `payment_transactions`, bucket `invoices` | `get_public_business_info`, `admin_generate_invoice_for_order`, `admin_attach_invoice_pdf` | **LIVE** |
| **Schedule** (`/schedule`) | [schedule-repository.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/repositories/schedule-repository.ts) | `ordering_schedules`, `ordering_schedule_exceptions` | None | **LIVE** |
| **Notifications** (`/notifications`) | [notifications-repository.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/repositories/notifications-repository.ts) | `notifications`, `retailers` | None (DB webhook triggers push Edge Function) | **LIVE** |
| **Reports** (`/reports`) | [reports-repository.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/repositories/reports-repository.ts) | `orders`, `retailers`, `v_daily_revenue_summary`, `v_top_products_summary`, `v_retailer_360_summary` | None | **LIVE** |
| **Audit Trail** (`/audit`) | [audit-repository.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/repositories/audit-repository.ts) | `audit_logs` | `verify_audit_log_chain` | **LIVE** |
| **Settings & Staff** (`/settings`) | [business-settings-repository.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/repositories/business-settings-repository.ts), [staff-repository.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/lib/repositories/staff-repository.ts) | `business_settings`, `user_roles`, `profiles` | Auth `signInWithPassword` + `updateUser` | **LIVE** |

---

## 5. API Integration Status

- **Next.js Route Handlers (`yog_milk_admin/app/api/**`):** **None (`0` routes).** No `app/api` directory exists. All data, auth, storage, and RPC calls go directly from Next.js browser/server/middleware clients to Supabase Cloud (`https://vnojbpbldezaxiszzgpc.supabase.co`).
- **Supabase RPC Parameter Alignment:** Automated static cross-check of all 12 RPC invocations in `yog_milk_admin/lib/repositories/*.ts` against the latest `CREATE OR REPLACE FUNCTION` signatures across `supabase/migrations/*.sql` confirmed **100% parameter name and type match** (zero unknown tables, views, buckets, or mismatched RPC argument names).
- **Supabase Edge Functions (`supabase/functions/`):**
  - [health/index.ts](file:///d:/YogMilk/yog_milk_customer/supabase/functions/health/index.ts), `send-push-notification/index.ts`, and `send-sms-msg91/index.ts` exist on backend.
  - Admin Panel does not directly invoke HTTP Edge Functions; push notifications fire asynchronously via the PostgreSQL `AFTER INSERT ON public.notifications` Database Webhook (`20261203000300_vault_backed_notification_webhook.sql`).
  - Note: [supabase/functions/_shared/supabase.ts](file:///d:/YogMilk/yog_milk_customer/supabase/functions/_shared/supabase.ts#L33-L47) calls `createClient(url, anonKey, ...)` using Edge Function secrets, which requires a valid user `Authorization: Bearer <access_token>` header when calling `health`.

---

## 6. Complete Login Flow Trace & Exact Failure Point

### Step-by-Step Code Flow
1. **Route Entry (`GET /login`):**
   - [middleware.ts](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/middleware.ts#L16-L62) loads `NEXT_PUBLIC_SUPABASE_URL` & `NEXT_PUBLIC_SUPABASE_ANON_KEY`, creates `createServerClient`, and calls `supabase.auth.getUser()`. Since no valid session cookie exists, `/login` renders (`HTTP 200`).
2. **Form Validation ([app/login/page.tsx](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/app/login/page.tsx#L70-L83)):**
   - `loginSchema.safeParse({ email, password })` trims whitespace on `email` and validates email format (`z.string().trim().email(...)`) and non-empty `password` (`z.string().min(1)` — **does not trim `password`**).
3. **Supabase Auth Credential Verification ([app/login/page.tsx](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/app/login/page.tsx#L87-L97)):**
   - Calls `createSupabaseBrowserClient().auth.signInWithPassword({ email: parsed.data.email, password: parsed.data.password })`.
   - Sends `POST https://vnojbpbldezaxiszzgpc.supabase.co/auth/v1/token?grant_type=password` with `apikey: <NEXT_PUBLIC_SUPABASE_ANON_KEY>`.
   - **>>> EXACT FAILURE POINT <<<**
     GoTrue responds with **`HTTP 400`** (`{"code":400,"error_code":"invalid_credentials","msg":"Invalid login credentials"}`).
     Line 93 (`if (signInError)`) immediately triggers `setErrorMessage("Invalid email or password.")`, stops loading, and returns.
4. **Steps Never Reached During Failure:**
   - `verifyActiveAdminSession(supabase)` (`app/login/page.tsx` line 99 -> `lib/auth/admin-rbac.ts`) — **Not Reached.**
     *(If reached and failed, UI would display `"Access denied: This account does not have an active administrator role."` or `"Your administrator account is inactive. Contact a SUPER_ADMIN."` — NOT invalid credentials.)*
   - `router.replace(safeTarget)` -> `middleware.ts` `user_roles` check -> `app/(dashboard)/layout.tsx` -> `AuthProvider` — **Not Reached.**

### Why `"Invalid login credentials"` vs. `"Invalid email or password."`?
- Supabase GoTrue literally returns `"Invalid login credentials"` (`error_code: "invalid_credentials"`) in the HTTP `400` JSON response body (visible in browser DevTools Network tab or Console), while `app/login/page.tsx` line 94 converts any `signInError` into the UI alert text `"Invalid email or password."`.

---

## 7. Root Cause Analysis (Confirmed Facts vs. Unverified External Factors)

### Ruled Out Locally (Confirmed Working on This Laptop)
1. **Not a broken codebase / commit drift:** Git `HEAD` (`e005ef3`) matches `origin/main` cleanly; `app/login/page.tsx`, `middleware.ts`, `lib/supabase/*`, `lib/auth/admin-rbac.ts`, and `AuthContext.tsx` have zero edits since Stage 6.7c (`789c7fd`), when live login succeeded.
2. **Not the Next.js / SWC WASM patch or typography change:** `.next/static/chunks/app/login/page.js`, `.next/server/app/login/page.js`, and `.next/server/middleware.js` compile with the exact `.env.local` URL and key.
3. **Not an invalid API key or unreachable Supabase project:** Live probe confirmed `https://vnojbpbldezaxiszzgpc.supabase.co` accepts `.env.local`'s `sb_publishable_...` key (`400 invalid_credentials` on dummy credentials vs `401 Invalid API key` on an invalid key).
4. **Not a `public.user_roles` or `public.profiles` RLS / role-table failure:** Failure occurs upstream in `supabase.auth.signInWithPassword` before PostgreSQL role/profile tables are queried.

### Root Causes Explaining Why Login Works on Friend's Laptop But Fails Here

Because local `.env.local` files are excluded from Git (`.gitignore`) and `auth.users` lives in remote Supabase Cloud, the divergence lies outside tracked source code in one of these **two specific areas**:

1. **Different `.env.local` / Target Supabase Project Between Laptops (Highest Likelihood):**
   - [yog_milk_admin/.env.local](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/.env.local) was created/edited locally (`13-12-2026 14:03:58`) and targets project ref **`vnojbpbldezaxiszzgpc`** (`yog-milk-development`).
   - Your friend's laptop has its own untracked `.env.local`. If the friend's `.env.local` points to a **different Supabase project** (e.g., a separate development/staging/personal Supabase project or local `http://127.0.0.1:54321` instance) where that email/password exists—or if the admin account was created only on the friend's Supabase project—then the exact same credentials will succeed there and return `HTTP 400 Invalid login credentials` against `vnojbpbldezaxiszzgpc` here.
2. **Account / Password / Confirmation State on `vnojbpbldezaxiszzgpc` (If Both Laptops Target `vnojbpbldezaxiszzgpc`):**
   - Because both laptops hit the same GoTrue server if their `NEXT_PUBLIC_SUPABASE_URL` matches, identical trimmed email + exact password bytes **cannot** produce two different server results on the same project unless:
     - **Different email/password string actually submitted on this laptop:** e.g., browser autofill overriding the password field, trailing/leading space in the password (recall `loginSchema` trims `email` but **not** `password`), keyboard layout/Caps Lock, or using placeholder emails from older docs instead of the real `auth.users` account.
     - **Recent password change / reset or unconfirmed/disabled state in `auth.users`:** e.g., if the friend changed the password via `/settings` or `/reset-password` (or still has an older cached session cookie on their laptop, so they are already logged in via refresh token without needing `signInWithPassword`!), or if `auth.users.email_confirmed_at` is `NULL` (since `mailer_autoconfirm` is `false` on `vnojbpbldezaxiszzgpc`!) and GoTrue error masking on line 94 hides the exact GoTrue reason behind `"Invalid email or password."`.

---

## 8. Issues Requiring Further Investigation (Out-of-Workspace Checks)

Because the codebase & local `.env.local` gateway connectivity are verified healthy, confirm the following outside the workspace before changing any code:

1. **Compare `NEXT_PUBLIC_SUPABASE_URL` Between Laptops:**
   - Verify whether your friend's `yog_milk_admin/.env.local` also sets `NEXT_PUBLIC_SUPABASE_URL=https://vnojbpbldezaxiszzgpc.supabase.co` or points to a different project ref / local URL. (Do not send raw keys in chat—compare only the URL / project ref.)
2. **Check `auth.users` & `public.user_roles` in Supabase Dashboard (`vnojbpbldezaxiszzgpc`):**
   - Open **Supabase Dashboard -> Authentication -> Users** for project `vnojbpbldezaxiszzgpc` (`yog-milk-development`) and verify:
     - Does the exact admin email you are typing exist in `auth.users`?
     - Is `Email Confirmed` (`email_confirmed_at`) non-null and not banned (`banned_until IS NULL`)?
     - Has the password been changed recently (or is the friend's laptop only staying signed in via an existing browser session)?
   - In **SQL Editor**, verify linkage: `profiles.id = auth.users.id` and `user_roles.user_id = auth.users.id` with `is_active = TRUE` and an approved `role`.
3. **Inspect Browser DevTools Network Response on `/login`:**
   - When clicking **Sign In**, inspect the `POST .../auth/v1/token?grant_type=password` request in Browser DevTools (**Network** tab):
     - Confirm the request host (`vnojbpbldezaxiszzgpc.supabase.co` vs anything else).
     - Inspect the exact `error_code` and `msg` JSON returned by GoTrue (e.g., `invalid_credentials` vs `email_not_confirmed` vs `user_banned`).

---

## 9. Recommended Fixes (Recommendations Only — Not Implemented)

1. **Environment Alignment Across Laptops (Operational Fix — Highest Priority):**
   - Confirm the canonical shared Supabase project URL (`https://vnojbpbldezaxiszzgpc.supabase.co` vs team's active project) and ensure **both** laptops use matching `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_ANON_KEY` in `yog_milk_admin/.env.local`.
   - If the active project's admin password was updated or the user was never created in `vnojbpbldezaxiszzgpc`, either reset the password via `/login` -> **Forgot password?** (if SMTP/redirect allowlist is configured) or via **Supabase Dashboard -> Authentication -> Users**, and verify a matching `public.profiles` + active `public.user_roles` row exists.
2. **Stop Masking Non-Credential Auth Errors in [app/login/page.tsx](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/app/login/page.tsx#L93-L97):**
   - Map `signInError.code` cleanly instead of collapsing every GoTrue failure into `"Invalid email or password."`:
     - `invalid_credentials` -> `"Invalid email or password."`
     - `email_not_confirmed` -> `"Administrator email is not confirmed in Supabase Auth."`
     - `over_request_rate_limit` / status `429` -> `"Too many login attempts. Please wait before retrying."`
     - Other non-400 errors -> `"Authentication service error (${signInError.status}). Please retry."`
3. **Support Both `NEXT_PUBLIC_SUPABASE_ANON_KEY` and `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`:**
   - Update `lib/supabase/client.ts`, `lib/supabase/server.ts`, and `middleware.ts` to read `process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY ?? process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` so `.env.local` setups using Supabase's newer publishable variable name alone do not fail with missing-env errors.
4. **Update [yog_milk_admin/.env.example](file:///d:/YogMilk/yog_milk_customer/yog_milk_admin/.env.example) Documentation:**
   - Clarify in `.env.example` that the target project must have matching provisioned admin `auth.users`, `public.profiles`, and `public.user_roles` rows, and mention `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` / legacy `ANON_KEY` compatibility.
5. **Security & Completeness Enhancements (Low Priority / Separate Task):**
   - Implement server-side/Edge Function audit logging for `ADMIN_LOGIN_FAILED`, `ADMIN_PASSWORD_CHANGED`, and `ADMIN_PASSWORD_RESET_COMPLETED` to satisfy `AC-2.2`, `AC-5.3`, and `AC-6.2`.
   - Align `notifications_insert_admin` RLS policy with UI RBAC (`SUPER_ADMIN`, `DISPATCH_COORDINATOR`) if `ACCOUNTS_EXECUTIVE` / `WAREHOUSE_SUPERVISOR` should not send broadcasts directly.
