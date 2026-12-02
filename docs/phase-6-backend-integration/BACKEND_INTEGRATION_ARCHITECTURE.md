# YOG MILK — Backend Integration Architecture (`BACKEND_INTEGRATION_ARCHITECTURE.md`)
*Date: 1 December 2026 | Project: `yog-milk-development` (`vnojbpbldezaxiszzgpc`)*

---

## 1. End-to-End Topology
- **Flutter Retailer App (`yog_milk_retailer`):** Connects via `supabase_flutter` (Anon Key + User JWT) for Phone+OTP Auth, RLS-protected reads (`products`, `categories`, `orders`, `payments`, `deliveries`, `invoices`, `notifications`, `retailer_addresses`, `ordering_schedules`), Realtime subscriptions, and `SECURITY DEFINER` RPCs (`place_retailer_order`, `cancel_order_atomic`, `mark_notification_read`, `register_device_token`).
- **Admin Web Dashboard (`yog_milk_admin`):** Connects via `@supabase/ssr` + `@supabase/supabase-js` (Next.js App Router, Anon Key + Admin Staff JWT) for RLS-protected reads and `SECURITY DEFINER` admin RPCs (`admin_update_retailer_status`, `admin_verify_retailer_document`, `admin_advance_order_status`, `assign_delivery_driver`, `update_delivery_status`, `record_manual_payment`, `record_payment_refund`, `cancel_order_atomic`, `verify_audit_log_chain`).
- **Supabase Edge Functions (`supabase/functions/`):** Trusted Deno runtime holding server-only secrets (`SUPABASE_SERVICE_ROLE_KEY`, `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`, `FIREBASE_SERVICE_ACCOUNT_JSON`, `MSG91_AUTH_KEY`).

## 2. Phone + OTP Authentication Strategy (Stage 6.5)
- **Single Auth Authority:** Supabase Auth (`auth.users`) is the sole OTP & JWT authority—do **not** build a second custom OTP table or auth system.
- **MSG91 Decision:** Use Supabase Auth's native Phone OTP flow. Configure **MSG91** via Supabase Auth's **Send SMS Hook** (`send-sms-msg91` Edge Function) only if native Twilio/MessageBird is not used—avoiding any duplicate OTP verification logic.

## 3. Security & Governance Boundaries
- Never expose `SUPABASE_SERVICE_ROLE_KEY`, `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`, `FIREBASE_SERVICE_ACCOUNT_JSON`, or `MSG91_AUTH_KEY` in Flutter or browser bundles.
- Preserve Non-GST billing, zero credit features, advisory-only `stock_in_crates`, and manual admin delivery updates.

---

## 4. Admin Authentication and Initial Administrator Provisioning

### 4.1 Implementation Status Distinction
- **Implemented (DB Layer):** `auth.users`, `public.profiles`, `public.user_roles` (`admin_role` enum + `is_active`), `is_admin_staff()`, `has_admin_role()`, and `user_roles_manage_super_admin` RLS.
- **Partially Implemented (Admin UI/Config):** `/login` page shell and `supabase/config.toml` `[auth]` block (currently mock-only in UI; `enable_signup = true` needs restriction/enforcement).
- **Not Implemented:** Live Supabase email/password sign-in, Next.js SSR auth middleware, `user_roles` gate, initial `SUPER_ADMIN` provisioning, password change with current-password verification, forgot/reset password flow, and auth security audit logging.

### 4.2 Authentication & Authorization Model (No Public Admin Registration)
- **Single Auth Authority:** Admin staff authenticate via Supabase Auth Email + Password (`supabase.auth.signInWithPassword({ email, password })`) inside `yog_milk_admin` (`@supabase/ssr`).
- **No Duplicate Admin Tables:** Reuse `auth.users` + `public.profiles` + `public.user_roles`. Do **not** create `admin_details` or store plaintext passwords in any table.
- **Supabase Signup Configuration (Preserving Retailer Phone + OTP):**
  - Keep global `[auth] enable_signup = true` in Supabase Auth so self-service **Retailer Phone + OTP** registration continues to work without interruption. Disabling global signup would break new retailer onboarding.
  - Enforce **"No Public Admin Registration"** by: (1) exposing zero `/signup` UI or `auth.signUp()` calls in `yog_milk_admin`, (2) protecting `public.user_roles` with `user_roles_manage_super_admin` RLS so no self-signed-up user can grant themselves an admin role, and (3) verifying `public.user_roles` (`is_active = TRUE`) on both Next.js server/middleware and PostgreSQL RLS/RPCs.
- **Session & Cookie Configuration (`@supabase/ssr`):**
  - Standard `@supabase/ssr` shares session cookies between `createServerClient` (Next.js middleware/Server Components) and `createBrowserClient` (client components). Because browser-side Supabase queries and `onAuthStateChange` must read the session, `@supabase/ssr` cookies are **not** `HttpOnly` by default (`SameSite=Lax`, `Secure` on HTTPS, `Path=/`). Never expose `SUPABASE_SERVICE_ROLE_KEY` in browser code or client bundles; keep all privileged calls server-side or in PostgreSQL `SECURITY DEFINER` RPCs.
- **Defense-in-Depth Backend Authorization & Corrective Migration (`20261201001400_phase_6_admin_rbac_alignment.sql`):**
  - Next.js `middleware.ts` provides UX route protection only; **all authoritative enforcement lives in PostgreSQL RLS (`is_admin_staff()`, `has_admin_role(...)`) and `SECURITY DEFINER` RPCs**.
  - Corrective migration `20261201001400_phase_6_admin_rbac_alignment.sql` (staged for review, not yet applied) aligns catalog, ordering schedule, `retailer-documents` storage, `admin_advance_order_status`, `assign_delivery_driver` (removing `WAREHOUSE_SUPERVISOR`), and `update_delivery_status` (limiting `WAREHOUSE_SUPERVISOR` to `PICKED_UP` handover only).

### 4.3 Initial `SUPER_ADMIN` Provisioning Architecture
- **Step 1 (Supabase Auth Identity — Out-of-Band):** An authorized owner or developer creates the first administrator in Supabase Dashboard (**Authentication → Users → Add User**, auto-confirm email) or via a one-time server-side script using `supabase.auth.admin.createUser({ email, password, email_confirm: true })`. Never commit passwords or `SERVICE_ROLE_KEY` to Git, migrations, or `.env.example`.
- **Step 2 (Profile & Role Association via SQL):** After inspecting the created `auth.users.id`, bind the profile and `SUPER_ADMIN` role in SQL:
  ```sql
  INSERT INTO public.profiles (id, full_name, email, preferred_language)
  VALUES ('<AUTH_USER_UUID>', '<OWNER_FULL_NAME>', '<ADMIN_EMAIL>', 'en')
  ON CONFLICT (id) DO UPDATE SET full_name = EXCLUDED.full_name, email = EXCLUDED.email;

  INSERT INTO public.user_roles (user_id, role, is_active)
  VALUES ('<AUTH_USER_UUID>', 'SUPER_ADMIN', TRUE)
  ON CONFLICT (user_id) DO UPDATE SET role = 'SUPER_ADMIN', is_active = TRUE;
  ```
- **Subsequent Admin Staff:** Only an authenticated `SUPER_ADMIN` may invite/provision additional staff (`DISPATCH_COORDINATOR`, `ACCOUNTS_EXECUTIVE`, `WAREHOUSE_SUPERVISOR`) via a trusted server route / Edge Function calling `supabase.auth.admin.inviteUserByEmail(...)` + inserting into `profiles` and `user_roles`.

### 4.4 Password Change, Forgot/Reset Password & Security Auditing
- **Change Password (Authenticated):** Requires entering `currentPassword`, `newPassword`, and `confirmPassword`. Re-authenticates the signed-in admin via `signInWithPassword({ email: currentUser.email, password: currentPassword })` before calling `supabase.auth.updateUser({ password: newPassword })`, ensuring compromised idle sessions cannot silently change passwords.
- **Forgot / Reset Password:** `/login` "Forgot password?" triggers `supabase.auth.resetPasswordForEmail(email, { redirectTo: '${SITE_URL}/reset-password' })` with generic confirmation copy (no email enumeration). The `/reset-password` route handles the Supabase recovery session (`PASSWORD_RECOVERY` / PKCE code exchange) and calls `supabase.auth.updateUser({ password: newPassword })`, then redirects to `/login`.
- **Security Event Auditing:** Log `ADMIN_LOGIN_SUCCESS`, `ADMIN_LOGIN_FAILED`, `ADMIN_ROLE_DENIED`, `ADMIN_PASSWORD_CHANGED`, and `ADMIN_PASSWORD_RESET_REQUESTED` via a trusted server/Edge endpoint calling `public.write_audit_log(...)` (never logging passwords, tokens, or OTPs).
