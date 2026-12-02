# YOG MILK — Admin Authentication Acceptance Criteria (`ADMIN_AUTHENTICATION_ACCEPTANCE_CRITERIA.md`)
*Date: 1 December 2026 | Target: `yog_milk_admin` + Supabase Cloud (`yog-milk-development`)*

---

## Purpose
Testable pre-implementation acceptance criteria for Admin Dashboard authentication, initial `SUPER_ADMIN` provisioning, password lifecycle management, and backend role/status authorization. All checks must pass in Stage 6.8 before production cutover.

---

## 1. Initial `SUPER_ADMIN` Provisioning
- **AC-1.1 (Auth Account Creation):** First `SUPER_ADMIN` account is created via Supabase Dashboard (**Authentication → Users → Add User**) or a one-time out-of-band `supabase.auth.admin.createUser(...)` call with `email_confirm: true`.
- **AC-1.2 (Zero Plaintext Passwords):** No plaintext password, temporary password, or `SUPABASE_SERVICE_ROLE_KEY` is stored in PostgreSQL tables, migrations, `.env.example`, or Git history.
- **AC-1.3 (SQL Profile & Role Binding):** `public.profiles` and `public.user_roles` (`role = 'SUPER_ADMIN'`, `is_active = TRUE`) are populated via SQL referencing the created `auth.users.id`.
- **AC-1.4 (No Public Admin Registration):** `yog_milk_admin` exposes no `/signup` or self-registration route, and `enable_signup = true` remains active in Supabase Auth solely so Retailer Phone + OTP registration continues to function.

## 2. Valid and Invalid Login
- **AC-2.1 (Valid Admin Login):** Entering valid email and password on `/login` authenticates via `supabase.auth.signInWithPassword`, verifies an active `public.user_roles` row (`is_active = TRUE`), persists `@supabase/ssr` session cookies (`SameSite=Lax`, `Secure` in HTTPS production; readable by `createBrowserClient` for client/server session sync unless a strict BFF proxy is used), and navigates to `/`.
- **AC-2.2 (Invalid Credentials):** Entering an incorrect password or unregistered email displays a clear inline error (`Invalid email or password`), keeps the user on `/login`, creates no session cookie, and logs `ADMIN_LOGIN_FAILED` (without logging any password).
- **AC-2.3 (UI Controls):** Password input includes a working visibility toggle, client-side Zod validation (valid email, non-empty password), and a disabled loading state during submission. No hardcoded preset credentials or role quick-pick buttons exist.

## 3. Unauthorized Retailer Access
- **AC-3.1 (Retailer Blocked at Login & Middleware):** If a user registered via Phone + OTP (who has zero rows in `public.user_roles`) attempts to access `/login` or any `(dashboard)` route with a valid JWT, Next.js middleware/server verification immediately calls `supabase.auth.signOut()` and redirects to `/login?error=unauthorized`.
- **AC-3.2 (Backend RLS & RPC Denial):** Direct API/SQL calls made with a Retailer JWT against admin views/tables (`v_admin_dashboard_kpis`, `audit_logs`, `business_settings`, `user_roles`) or admin RPCs (`admin_advance_order_status`, `record_manual_payment`, `assign_delivery_driver`, `admin_update_retailer_status`) return 0 rows or raise `42501` / authorization error.

## 4. Inactive Administrator Access
- **AC-4.1 (Deactivated Staff Rejected):** When `public.user_roles.is_active` is set to `FALSE` for an admin user, Next.js middleware immediately signs them out on their next request or login attempt and displays an account-deactivated error on `/login`.
- **AC-4.2 (Database Rejection):** `public.is_admin_staff()` and `public.has_admin_role(...)` evaluate `is_active = TRUE`; therefore, any direct Supabase REST/RPC call using a deactivated admin's existing JWT is rejected by PostgreSQL RLS and RPCs even before token expiry.

## 5. Password Change
- **AC-5.1 (Current Password Verification):** On `/settings` → Account Security, changing password requires `currentPassword`, `newPassword`, and `confirmPassword`.
- **AC-5.2 (Wrong Current Password):** Submitting an incorrect `currentPassword` fails `signInWithPassword` re-authentication, aborts `updateUser`, and displays an inline error.
- **AC-5.3 (Successful Password Change):** Submitting a valid `currentPassword` and matching strong `newPassword` updates the password via `supabase.auth.updateUser({ password })`, logs `ADMIN_PASSWORD_CHANGED`, and subsequent logins succeed only with the new password.

## 6. Password Recovery (Forgot & Reset Password)
- **AC-6.1 (Recovery Request):** Clicking `"Forgot password?"` on `/login` and submitting an email invokes `supabase.auth.resetPasswordForEmail(email, { redirectTo: '<SITE_URL>/reset-password' })` and displays generic confirmation copy without leaking whether the email exists.
- **AC-6.2 (Reset Route Execution):** Opening the emailed recovery link routes to `/reset-password`, establishes the recovery session, validates password strength + confirmation match, updates the password via `supabase.auth.updateUser({ password })`, logs `ADMIN_PASSWORD_RESET_COMPLETED`, and redirects to `/login`.
- **AC-6.3 (Old Password Invalidated):** After recovery, login with the old password fails and login with the new password succeeds.

## 7. Session Expiry
- **AC-7.1 (Automatic Refresh & Expiry Redirect):** `@supabase/ssr` middleware refreshes valid refresh tokens transparently; once the session expires or refresh token is revoked, navigating to any `(dashboard)` route redirects cleanly to `/login` without uncaught crashes or stale mock data.

## 8. Logout
- **AC-8.1 (Complete Sign-Out):** Clicking Logout invokes `supabase.auth.signOut()`, clears `@supabase/ssr` auth cookies and client auth context state, and redirects to `/login`.
- **AC-8.2 (Post-Logout Route Protection):** Pressing browser Back or navigating directly to `/orders`, `/payments`, or `/settings` after logout redirects to `/login`.

## 9. Role-Based Permissions (DB + UI Alignment)
- **AC-9.1 (`SUPER_ADMIN`):** Full administrative access across all modules, `business_settings`, `user_roles`, and `verify_audit_log_chain()`.
- **AC-9.2 (`ACCOUNTS_EXECUTIVE`):** Can call `record_manual_payment()`, `record_payment_refund()`, `admin_update_retailer_status()`, `admin_verify_retailer_document()`, access `retailer-documents` / `payment-receipts` / `invoices`, and view financial reports; **blocked** at DB level from `categories`/`products` writes, `ordering_schedules` writes, `admin_advance_order_status()`, `assign_delivery_driver()`, `update_delivery_status()`, `business_settings`, `user_roles`, and `verify_audit_log_chain()`.
- **AC-9.3 (`DISPATCH_COORDINATOR`):** Can call `admin_advance_order_status()`, `assign_delivery_driver()`, `update_delivery_status()` (all delivery tracking transitions), and manage `ordering_schedules` / `ordering_schedule_exceptions`; **blocked** at DB level from `record_manual_payment()`, `record_payment_refund()`, `admin_update_retailer_status()`, `admin_verify_retailer_document()`, `categories`/`products` writes, `business_settings`, `user_roles`, and `verify_audit_log_chain()`.
- **AC-9.4 (`WAREHOUSE_SUPERVISOR`):** Can manage `categories`, `products`, and `product-images`, call `admin_advance_order_status()`, and record warehouse handover (`update_delivery_status(..., 'PICKED_UP')` from `ASSIGNED`); **explicitly blocked** at DB level from `assign_delivery_driver()`, `OUT_FOR_DELIVERY` / `DELIVERED` / `DELIVERY_FAILED` / `RETURNED` delivery updates, `ordering_schedules` writes, `record_manual_payment()`, `record_payment_refund()`, `admin_update_retailer_status()`, `admin_verify_retailer_document()`, `business_settings`, `user_roles`, and `verify_audit_log_chain()`.

## 10. Privilege Escalation Attempts
- **AC-10.1 (Self-Role Promotion Blocked):** An authenticated `ACCOUNTS_EXECUTIVE`, `DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR`, or Retailer attempting `INSERT` or `UPDATE` on `public.user_roles` (e.g., setting `role = 'SUPER_ADMIN'` or `is_active = TRUE`) is rejected by `user_roles_manage_super_admin` RLS (`42501`).
- **AC-10.2 (Public `auth.signUp` Cannot Gain Admin Access):** Even if someone calls Supabase `auth.signUp({ email, password })` directly using the public Anon Key, no `user_roles` row is created, `is_admin_staff()` returns `FALSE`, and `/login` + `middleware.ts` deny access and sign them out.
- **AC-10.3 (Direct RPC Bypass Blocked):** Bypassing the Next.js UI and calling `POST /rest/v1/rpc/verify_audit_log_chain` or `POST /rest/v1/rpc/record_manual_payment` with a non-authorized JWT fails inside PostgreSQL `has_admin_role(...)`.
