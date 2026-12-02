# YOG MILK — Stage 6.7c Live Acceptance Testing Report (`STAGE_6_7C_ACCEPTANCE_REPORT.md`)
*Date: 1 December 2026 | Target Project: `yog-milk-development` (`vnojbpbldezaxiszzgpc`)*

---

## 1. Acceptance Test Matrix

| Test | Expected Result | Actual Result | Status | Evidence |
|---|---|---|---|---|
| **Unauthenticated access** | Protected routes redirect to `/login`; `/login` & `/reset-password` load | `/`, `/dashboard`, `/orders`, `/settings` returned `HTTP 307` → `/login`; `/login`, `/reset-password` returned `HTTP 200` | **PASS** | `Invoke-WebRequest -MaximumRedirection 0` against `http://localhost:3000` |
| **Admin authentication (valid & invalid login)** | Valid `SUPER_ADMIN` logs in and shows `Aman Surywanshi` / `SUPER_ADMIN`; invalid password rejected | Owner confirmed all browser login checks passed; discovered login button re-enabled during async redirect (`app/login/page.tsx`) — **repaired & rebuilt** | **PASS (Repaired & Rebuilt)** | Owner live browser verification + `app/login/page.tsx` (`isRedirecting` state) + `npm run build` (`Exit Code: 0`) |
| **Session persistence** | Session persists across page refresh and protected navigation | Owner confirmed session persisted across refresh and navigation | **PASS** | Owner live browser verification (`@supabase/ssr` + `middleware.ts`) |
| **Logout** | Sign out clears session and subsequent protected route access redirects to `/login` | Owner confirmed logout terminated session and redirected protected routes to `/login` | **PASS** | Owner live browser verification (`ProfileMenu.tsx` / `Sidebar.tsx`) |
| **Business Settings persistence** | Live DB values load; authorized `SUPER_ADMIN` save persists across reload; original value restored | Owner confirmed `/settings` loaded live DB values, saved, persisted across refresh, and restored | **PASS** | Owner live browser verification + Stage 6.1 DB RLS/trigger verification |
| **Edge Function `/functions/v1/health` (unauth & CORS)** | Unauthenticated `GET` → `401`; allowlisted `OPTIONS` → `204`; disallowed `OPTIONS` → `403` | `GET` → `401`; `OPTIONS localhost:3000` → `204`; `OPTIONS evil.example` → `403` | **PASS** | Live `Invoke-WebRequest` against `https://vnojbpbldezaxiszzgpc.supabase.co/functions/v1/health` |
| **Edge Function `/functions/v1/health` (authenticated JWT)** | Authenticated `SUPER_ADMIN` JWT returns `200`; non-admin returns `403` | Not executed via CLI to avoid extracting/printing user JWTs | **NOT TESTED** | Deferred to Stage 6.8 API harness with isolated test token |
| **Password recovery & Change password** | Recovery email redirects to `/reset-password`; Change password requires current password | Owner reported all tests passed; Supabase Dashboard `http://localhost:3000/reset-password` allowlist uninspectable via SQL | **PASS (Owner-confirmed)** | Owner live browser verification; `app/reset-password/page.tsx` & `settings/page.tsx` compiled |
| **Inactive / unauthorized account protection & RLS** | No-role, `is_active = FALSE`, and non-`SUPER_ADMIN` users blocked from `business_settings` & `user_roles` | `stage_6_7c_auth_rls_test.sql` (`BEGIN; ... ROLLBACK;`) rejected all unauthorized accesses | **PASS** | Database test (`Exit Code: 0`) + `middleware.ts` / `(dashboard)/layout.tsx` |
| **Security regression checks** | Zero `SERVICE_ROLE_KEY`, retired roles, or `localStorage` auth flags in `.next/static` | `0` forbidden strings in rebuilt `.next/static`; zero `/signup` route; RLS/migrations unchanged | **PASS** | PowerShell `.next/static` JS scan (`0` matches, `Exit Code: 0`) |

---

## 2. Defect Found & Repaired During Stage 6.7c
- **Defect:** In `yog_milk_admin/app/login/page.tsx`, `finally { setIsLoading(false); }` ran immediately after `router.replace(safeTarget)` was triggered, re-enabling the login submit button while Next.js was still awaiting server-side `DashboardLayout` verification.
- **Repair:** Added `isRedirecting` state in `yog_milk_admin/app/login/page.tsx` so the submit button stays disabled (`"Redirecting to Operations Console..."`) until navigation completes, resetting `isLoading` only on validation/auth errors.
- **Post-Repair Checks:** `npm run typecheck` (`Exit 0`), `npm run lint` (`Exit 0`), `npm run build` (`Exit 0`), `.next/static` scan (`0` hits), and `npm run start` restarted on `http://localhost:3000`.

---

## 3. Business Settings Field Completeness Note
- **Editable in UI (and currently `PENDING_CONFIGURATION` in DB awaiting owner values):** `fssai_license_number`, `central_hub_address`, `operational_phone`.
- **Lacking UI Inputs in Preserved `settings/page.tsx` Design:** `escalation_email` (also `PENDING_CONFIGURATION` in DB), `delivery_fee`, `free_delivery_threshold`, `cod_max_order_amount` (loaded & validated in `BusinessSettingsService`, but no inputs exist in the preserved UI layout).

---

## 4. Final Stage 6.7c Status & Next Recommended Stage
- **Stage 6.7c Status:** **COMPLETE** (with `health` authenticated-JWT CLI invocation noted as `NOT TESTED` until Stage 6.8 test token harness, and owner recommended to re-verify the repaired login button loading state on `http://localhost:3000/login`).
- **Next Recommended Stage:** **Stage 6.7 (Remaining Admin Desks Wiring)** or **Stage 6.3 / 6.5** once owner supplies the required credentials/settings (`OWNER_INFORMATION_REQUIRED.md`). **Stopped here awaiting your instruction.**
