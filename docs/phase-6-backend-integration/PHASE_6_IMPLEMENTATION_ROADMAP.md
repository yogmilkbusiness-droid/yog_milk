# YOG MILK — Phase 6 Implementation Roadmap (`PHASE_6_IMPLEMENTATION_ROADMAP.md`)
*Incremental, Verifiable Execution Plan*
*Date: 1 December 2026*

---

## Stage-by-Stage Execution Order

| Stage | Scope | Gate / Verification |
|---|---|---|
| **6.1** | Business Settings & Environment Config | Populate owner-verified `business_settings`; create `.env.example` templates (zero secrets committed). |
| **6.2** | Supabase Edge Function Foundation | Create `supabase/functions/_shared/` (`cors.ts`, `supabase.ts`, `responses.ts`) and deploy to `yog-milk-development`. |
| **6.3** | Razorpay Integration | Implement & deploy `create-razorpay-order` and `razorpay-webhook`; verify HMAC-SHA256 + `FAILED → PAID` in Razorpay Test Mode. |
| **6.4** | FCM Push Notifications | Implement `send-push-notification` Edge Function + DB webhook; wire `firebase_messaging` in Flutter. |
| **6.5** | Phone + OTP / MSG91 Hook | Configure Supabase Auth Phone OTP + `send-sms-msg91` hook (if MSG91 chosen) without duplicating auth logic. |
| **6.6** | Flutter Retailer App Integration | Add `supabase_flutter` & `razorpay_flutter`; wire all 9 `Supabase*Repository` classes; run `flutter analyze` & `flutter test`. |
| **6.7** | Admin Web Dashboard Integration | Add `@supabase/supabase-js` & `@supabase/ssr`; wire all 15 admin routes to live DB/RPCs; run `typecheck`, `lint`, `build`. |
| **6.8** | End-to-End Verification | Test signup/OTP, approval, catalog, order placement, Razorpay/COD, delivery, invoices, notifications, RLS isolation, and audit chain. |

---

## Admin Authentication and Initial Administrator Provisioning

### Implementation Status
- **Implemented:** DB schema (`auth.users`, `profiles`, `user_roles`, `is_admin_staff()`, `has_admin_role()`, `user_roles_manage_super_admin` RLS).
- **Partially Implemented:** Admin `/login` UI shell and `supabase/config.toml` `[auth]` section.
- **Not Implemented:** Initial `SUPER_ADMIN` provisioning, live Supabase email/password login, Next.js SSR auth middleware, `user_roles` gate, password change, forgot/reset password flow, and auth event auditing.

### Integration into Stage 6.7 (Admin Web Dashboard Integration)
1. **6.7a — DB RBAC Alignment, Initial `SUPER_ADMIN` Provisioning & Auth Config:** Review and apply corrective migration `supabase/migrations/20261201001400_phase_6_admin_rbac_alignment.sql` to `yog-milk-development`; configure Supabase Auth `Site URL` & `/reset-password` redirect URLs; owner/developer creates initial `SUPER_ADMIN` in `auth.users` and associates `public.profiles` + `public.user_roles` (`role = 'SUPER_ADMIN'`, `is_active = TRUE`) via SQL.
2. **6.7b — `@supabase/ssr` Auth & Middleware:** Install `@supabase/supabase-js` and `@supabase/ssr`, retire `OPERATIONS_MANAGER` / `WAREHOUSE_DISPATCHER`, align `AuthContext` & `settings/page.tsx` RBAC matrix to DB `admin_role` enum, implement `middleware.ts` session refresh + `user_roles` (`is_active = TRUE`) enforcement, and remove mock preset login/role-switcher.
3. **6.7c — Login, Password Change & Recovery UI:** Wire `/login` (`signInWithPassword` + visibility toggle + error/loading states), `"Forgot password?"` (`resetPasswordForEmail`), `/reset-password` (`updateUser`), `/settings` Change Password (with current-password re-authentication), and server-side auth event logging to `write_audit_log`.

### Admin Authentication & Security Testing Plan (Stage 6.8 Gate)
| Test Case | Expected Result |
|---|---|
| **Valid `SUPER_ADMIN` / staff login** | `signInWithPassword` succeeds, `user_roles` (`is_active = TRUE`) verified, redirected to `/`, session persists across page reload. |
| **Invalid password / unknown email** | Login rejected with clear error message; `ADMIN_LOGIN_FAILED` audited; no session created. |
| **Retailer Phone+OTP user or `is_active = FALSE` admin attempts `/login`** | Immediately signed out / blocked with `403` / unauthorized banner; cannot access `/`, `/orders`, `/payments`, or `/settings`. |
| **Public admin registration attempt** | No `/signup` route exists; direct `auth.signUp` cannot insert into `public.user_roles` (`user_roles_manage_super_admin` RLS blocks it). |
| **Change password (wrong vs. valid current password)** | Wrong `currentPassword` fails re-auth and aborts update; valid `currentPassword` updates password in Supabase Auth and audits `ADMIN_PASSWORD_CHANGED`. |
| **Forgot & reset password flow** | `resetPasswordForEmail` sends recovery link to `/reset-password`; new password takes effect; old password fails on subsequent login. |
| **Logout & protected route access** | `signOut()` clears session cookies; navigating to `/orders` or `/settings` redirects to `/login`. |

> Full 10-section testable acceptance criteria are documented in [ADMIN_AUTHENTICATION_ACCEPTANCE_CRITERIA.md](file:///d:/FreeLancing/YOG%20milk/YOG_MILK/docs/phase-6-backend-integration/ADMIN_AUTHENTICATION_ACCEPTANCE_CRITERIA.md).
