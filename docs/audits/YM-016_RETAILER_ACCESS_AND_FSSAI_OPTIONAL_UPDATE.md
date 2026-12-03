# YM-016 Follow-Up — Remove Mandatory Retailer Verification & Make FSSAI Optional

**Date:** 2026-12-03  
**Project:** YOG MILK (`yog-milk-development` / `vnojbpbldezaxiszzgpc`)  
**Status:** **IMPLEMENTATION & AUTOMATED VERIFICATION COMPLETE**

---

## 1. Original Approval Restriction
- `public.retailers.approval_status` defaulted to `'WAITING_APPROVAL'::retailer_status`.
- RLS policy `retailers_insert_own_signup` required `approval_status = 'WAITING_APPROVAL'::retailer_status` on self-signup.
- Flutter `SupabaseAuthRepository.registerRetailer` inserted `'WAITING_APPROVAL'`, `AuthNotifier` mapped `waitingApproval` to `AuthStatus.pendingApproval`, and `RetailerRegistrationScreen` / `OtpVerificationScreen` / `SplashScreen` / `AppRouter` routed retailers to `/approval-pending`.
- Flutter `BusinessInfoScreen` & `AccountScreen` displayed a hardcoded `'21522026000412'` / `'FSSAI Verified Retailer'` instead of the retailer's actual optional `fssai_number`.

## 2. Files Modified
- **Supabase Migration:**
  - `supabase/migrations/20261203000100_remove_mandatory_retailer_approval.sql`
- **Flutter (`yog_milk_retailer`):**
  - `lib/src/core/mock_engine/contracts/auth_repository.dart`
  - `lib/src/core/auth/supabase_auth_repository.dart`
  - `lib/src/core/mock_engine/mock_auth_repository.dart`
  - `lib/src/core/mock_engine/auth_controller.dart`
  - `lib/src/features/auth/retailer_registration_screen.dart`
  - `lib/src/features/auth/otp_verification_screen.dart`
  - `lib/src/features/splash/splash_screen.dart`
  - `lib/src/core/router/app_router.dart`
  - `lib/src/features/account/account_screen.dart`
  - `lib/src/features/account/business_info_screen.dart`
  - `test/retailer_access_and_fssai_test.dart`
  - `test/supabase_auth_repository_test.dart`
  - `test/phone_auth_onboarding_test.dart`
  - `test/live_catalog_and_schedule_test.dart`
  - `test/account_analytics_features_test.dart`
- **Admin Dashboard (`yog_milk_admin`):**
  - `app/(dashboard)/retailers/page.tsx`
  - `app/(dashboard)/retailers/[id]/page.tsx`
  - `components/features/retailers/RetailerEditModal.tsx`

## 3. Database Objects Modified & Migrations Applied
- Applied `20261203000100_remove_mandatory_retailer_approval.sql` to `yog-milk-development` (`vnojbpbldezaxiszzgpc`):
  - `public.retailers.approval_status` default changed to `'APPROVED'::public.retailer_status`.
  - Existing `WAITING_APPROVAL` rows migrated to `'APPROVED'` (`0` pending rows existed; `6/6` retailers are `'APPROVED'`).
  - `retailers_insert_own_signup` policy updated to `WITH CHECK ((user_id = auth.uid()) AND (approval_status = 'APPROVED'::public.retailer_status) AND (has_pending_payment_block = false))`.
  - `public.retailers.fssai_number` verified already nullable `text` with no `NOT NULL` or `CHECK` constraints.

## 4. New Retailer Registration & Pending Retailer Behaviour
- **New Retailers:** `registerRetailer` inserts `approval_status = 'APPROVED'`; `AuthNotifier` resolves `AuthStatus.approved` immediately; `RetailerRegistrationScreen` navigates directly to `/home` with a welcome snackbar.
- **Existing Pending Retailers:** Migrated to `'APPROVED'` in PostgreSQL, and `parseApprovalStatus('WAITING_APPROVAL')` / `_mapApprovalStatus` map any legacy `WAITING_APPROVAL` state to `AuthStatus.approved` -> `/home`.
- **Route Guards:** `/approval-pending` redirects to `/home` (or `/welcome` if unauthenticated).

## 5. FSSAI Optional Implementation
- **Registration:** `FSSAI License Number (Optional)` allows empty/null; 14-digit regex validation runs only when non-empty.
- **Profile (`BusinessInfoScreen` & `AccountScreen`):** Hardcoded `'21522026000412'` removed; displays `'Not Provided'` when null/empty; added `Add` / `Edit` dialog calling `AuthNotifier.updateFssaiNumber(...)` to add, edit, or clear `fssai_number` (nullable).
- **Admin Dashboard:** Removed `Pending approval` filter card, `Approve Waiting` header button, and `Approve` / `Reject` pending row/detail actions; preserved `Put on Hold` (`SUSPENDED`) and `Activate`; standardized `"Not Provided"` display; added optional `FSSAI Number (Optional)` input to `RetailerEditModal`.

## 6. Security, RLS & Suspension Verification
- **PASS (Rolled-Back Live DB Test on `vnojbpbldezaxiszzgpc`):**
  - `is_approved_retailer()` returned `true` for `APPROVED` retailer (`f1111111-1111-1111-1111-111111111101`).
  - Cross-retailer RLS blocked reading Retailer B's `retailers`, `orders`, `invoices`, and `notifications` (`0` rows).
  - Authenticated retailer updating own `fssai_number` to `'11522036000192'` and clearing to `NULL` succeeded.
  - Retailer self-update of `approval_status` was blocked by `protect_retailer_privileged_columns()`.
  - After `service_role` set `approval_status = 'SUSPENDED'`, `is_approved_retailer()` returned `false` (blocking orders/broadcasts).

## 7. Build & Test Results
- **Flutter `flutter analyze`:** **PASS** (`No issues found!`, `exit 0`).
- **Flutter `flutter test`:** **119 passed, 1 pre-existing midnight-boundary failure** (`test/financial_communication_test.dart:336` expecting `'Today'` at `00:13 AM` local time; all auth, registration, router, FSSAI, catalog, cart, checkout, order, invoice, and overflow tests passed).
- **Flutter `flutter build apk --debug --no-pub`:** **PASS** (`build\app\outputs\flutter-apk\app-debug.apk` built in `78.2s`, `exit 0`).
- **Admin `npx tsx --test tests/notifications.test.ts tests/invoices.test.ts`:** **PASS** (`5/5` passed, `exit 0`).
- **Admin `npm run typecheck`:** **PASS** (`exit 0`).
- **Admin `npm run lint`:** **PASS** (`exit 0`, 2 pre-existing `<img>` warnings in `catalog/page.tsx` and `ProductDetailModal.tsx`).
- **Admin `npm run build`:** **PASS** (`exit 0`, 18/18 routes).

## 8. Remaining Blockers / Not Tested
- **NOT TESTED (Interactive Physical Device):** End-to-end OTP login + immediate registration + app restart on a physical Android device remains pending interactive QA.
