# YM-014 — Remaining QA Preparation Report

**Date:** 2026-12-02  
**Supabase Project:** `yog-milk-development` (`vnojbpbldezaxiszzgpc`)  
**Scope:** Read-only preparation for remaining multi-role RBAC, Retailer A/B cross-access, and un-invoiced order generation QA (`YM-014`). Zero Auth users, orders, invoices, payments, or RLS policies were modified.

---

## 1. Existing Test Accounts & Role Matrix

### 1.1 Existing Accounts Found in `yog-milk-development`
- **`SUPER_ADMIN` (Active Email Login):** `7ed97adc-b1f7-4d73-8e92-9caa76c8b086` (`Aman Surywanshi`, `profiles.email` present, `user_roles.role = 'SUPER_ADMIN'`, `is_active = true`). Currently signed into the QA Chrome session.
- **`SUPER_ADMIN` (Concurrency Fixture):** `f2222222-2222-2222-2222-222222222222` (`Conc Admin`, `profiles.email` null, `user_roles.role = 'SUPER_ADMIN'`, `is_active = true`). Not usable for email/password browser login.
- **Retailer Accounts (Concurrency Fixtures `CONC Shop 1`–`6`):**
  - `CONC Shop 1` (`id = e3394d0c-d2da-46a0-95da-44084b9388b8`, `user_id = f1111111-1111-1111-1111-111111111101`, `YM-ACC-1008`, `APPROVED`, owns `INV-2026-02005` with archived PDF `e3394d0c-d2da-46a0-95da-44084b9388b8/INV-2026-02005.pdf`).
  - `CONC Shop 2` (`id = 15840315-af43-4f52-b432-a0023ba0217e`, `user_id = f1111111-1111-1111-1111-111111111102`, `YM-ACC-1009`, `APPROVED`, owns `INV-2026-02006`).
  - `CONC Shop 3`–`6` (`user_id`s `...1103`–`...1106`, owning `INV-2026-02007`–`02010`).

### 1.2 Complete Required Test-Account Matrix

| Required Role | Existing Account | Associated Profile / Retailer | Required DB Permissions | Can Log In Now? | Additional Configuration Needed |
|---|---|---|---|---|---|
| **`SUPER_ADMIN`** | Yes (`Aman Surywanshi`) | `profiles` + `user_roles` (`SUPER_ADMIN`, active) | Full Admin RLS + `admin_generate_invoice_for_order`, `admin_attach_invoice_pdf`, `invoices` bucket R/W | **Yes** | None |
| **`ACCOUNTS_EXECUTIVE`** | **Missing** | Needs `auth.users` + `profiles` + `user_roles` (`ACCOUNTS_EXECUTIVE`) | Same invoice generation & PDF archival permissions as `SUPER_ADMIN` | **No** | Provision dev email/password user + `user_roles` row |
| **`DISPATCH_COORDINATOR`** | **Missing** | Needs `auth.users` + `profiles` + `user_roles` (`DISPATCH_COORDINATOR`) | `SELECT` on `invoices`/`invoice_items` & `invoices` bucket; **denied** (`42501`) on invoice generation/PDF attach RPCs & bucket writes | **No** | Provision dev email/password user + `user_roles` row |
| **`WAREHOUSE_SUPERVISOR`** | **Missing** | Needs `auth.users` + `profiles` + `user_roles` (`WAREHOUSE_SUPERVISOR`) | `SELECT` on `invoices`/`invoice_items` & `invoices` bucket; **denied** (`42501`) on invoice generation/PDF attach RPCs & bucket writes | **No** | Provision dev email/password user + `user_roles` row |
| **Retailer A** | Existing fixture (`CONC Shop 1`) or disposable QA Retailer A | `auth.users` (phone) + `profiles` + `retailers` (`APPROVED`) | `SELECT` own `invoices`/`invoice_items` & `<retailer_a_id>/*` in `invoices` bucket only | **No** (no live SMS OTP / test OTP configured) | Configure phone in Supabase Auth **Test Phone Numbers** (or create disposable QA Retailer A with Test OTP) |
| **Retailer B** | Existing fixture (`CONC Shop 2`) or disposable QA Retailer B | `auth.users` (phone) + `profiles` + `retailers` (`APPROVED`) | `SELECT` own `invoices`/`invoice_items` & `<retailer_b_id>/*` in `invoices` bucket only | **No** (no live SMS OTP / test OTP configured) | Configure phone in Supabase Auth **Test Phone Numbers** (or create disposable QA Retailer B with Test OTP) |

---

## 2. Missing Test Accounts & Recommended Provisioning Procedure

1. **Admin Staff Roles (3 missing accounts):**
   - Create 3 development-only email/password users in Supabase Auth (Dashboard -> Authentication -> Users, or Admin Auth API):
     - `qa.accounts@yogmilk.dev` -> insert `public.profiles` + `public.user_roles (role = 'ACCOUNTS_EXECUTIVE', is_active = true)`
     - `qa.dispatch@yogmilk.dev` -> insert `public.profiles` + `public.user_roles (role = 'DISPATCH_COORDINATOR', is_active = true)`
     - `qa.warehouse@yogmilk.dev` -> insert `public.profiles` + `public.user_roles (role = 'WAREHOUSE_SUPERVISOR', is_active = true)`
   - Store credentials locally in a non-committed QA vault/notes (never in Git).
2. **Retailer A & Retailer B (Phone OTP):**
   - Because `config.toml` `[auth.hook.send_sms]` (MSG91 `YM-018`) is not enabled yet, add 2 disposable test phone numbers + fixed 6-digit OTPs in **Supabase Dashboard -> Authentication -> Providers -> Phone -> Test Phone Numbers and OTPs**.
   - Sign in once with each test phone via OTP, or map them to 2 disposable `APPROVED` QA retailers (`QA Retailer A`, `QA Retailer B`) with 1 invoice each (and PDF archived in `<retailer_id>/<invoice_number>.pdf`).

---

## 3. Retailer A / B Cross-Access & Storage Testing Procedure

Once Retailer A and Retailer B sessions (JWTs) are available:
1. **Own-Invoice Read (`PASS` expected):**
   - Query `GET /rest/v1/invoices?select=*` and `GET /rest/v1/invoice_items?select=*` as Retailer A -> returns only Retailer A's invoice(s); same for Retailer B.
2. **Cross-Retailer Isolation (`0 rows` expected):**
   - Query `GET /rest/v1/invoices?id=eq.<retailer_b_invoice_id>` as Retailer A -> returns `[]` (`0` rows). Repeat in reverse (Retailer B querying Retailer A's invoice ID).
3. **Retailer Mutation Denial (`42501` expected):**
   - Call `POST /rest/v1/rpc/admin_generate_invoice_for_order` and `POST /rest/v1/rpc/admin_attach_invoice_pdf` as Retailer A -> both must fail with `42501` (`permission denied` / `Unauthorized`).
   - Attempt `POST /rest/v1/invoices` or `PATCH /rest/v1/invoices?id=eq.<retailer_a_invoice_id>` -> must fail with `42501` (`SELECT`-only table grant).
4. **Private Storage & Signed URL Isolation:**
   - As Retailer A, call `createSignedUrl("<retailer_a_id>/<inv_a>.pdf", 300)` -> succeeds (`200`), and fetching the signed URL returns `200 application/pdf`.
   - As Retailer A, call `createSignedUrl("<retailer_b_id>/<inv_b>.pdf", 300)` -> **must fail** (`400`/`403` because `invoices_read_own_or_admin` checks `(storage.foldername(name))[1] = current_retailer_id()::TEXT`).
   - As Retailer A, attempt to upload to `invoices/<retailer_a_id>/fake.pdf` -> **must fail** (only `SUPER_ADMIN` / `ACCOUNTS_EXECUTIVE` have `INSERT`/`UPDATE` policies).
   - **Signed URL Bearer Behaviour:** Verify that once a 300s signed URL expires (`> 300s`), fetching it returns `400`/`403`. (While valid within 300s, any signed URL acts as a bearer token by design — confirm it is never stored in DB or exposed in logs.)

---

## 4. Recommended Disposable QA Order for Invoice-Generation Testing (Test B)

- **Why existing Admin workflows create invoices automatically:** `place_retailer_order` inserts into `orders`, `order_items`, `invoices`, `invoice_items`, `deliveries`, and `payments` in one transaction. That is why all 6 existing orders already have invoices.
- **Safe Proposed Method (Requires Owner Approval):**
  1. Create 1 disposable `QA Test Retailer` (or use `QA Retailer A`) and insert 1 disposable `orders` row (`order_code = 'YM-QA-UNINVOICED-01'`, `order_status = 'CONFIRMED'`, `payment_status = 'PENDING'`, `subtotal = 500.00`, `delivery_charge = 0.00`, `total_payable = 500.00`) + 1 `order_items` row (`product_id` pointing to an existing active product, `quantity = 10`, `unit_price_snapshot = 50.00`, `line_total = 500.00`) **without** inserting into `invoices`.
  2. In Admin `/invoices`, click **+ Generate Invoice**, select `YM-QA-UNINVOICED-01`, and verify `admin_generate_invoice_for_order()` issues a new `INV-...` row + `invoice_items` + PDF archival.
  3. Call `admin_generate_invoice_for_order(order_id)` a second time and verify `{ success: true, already_exists: true }` (zero duplicate invoice created).

---

## 5. Security Review Summary

- **`public.invoices` & `public.invoice_items`:** `SELECT`-only grant for `authenticated`; `anon` has no grants; RLS (`invoices_select_own_or_admin`, `invoice_items_select_own_or_admin`) restricts reads to `retailer_id = public.current_retailer_id()` or `public.is_admin_staff()`.
- **`admin_generate_invoice_for_order()` & `admin_attach_invoice_pdf()`:** `SECURITY DEFINER`, `SET search_path TO ''`, `REVOKE ALL FROM PUBLIC`, `GRANT EXECUTE TO authenticated`, strict `has_admin_role(['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE'])` check, `FOR UPDATE` locking, `UNIQUE(order_id)` duplicate guard, and `<retailer_id>/%.pdf` path prefix validation.
- **Private `'invoices'` Bucket:** `public = FALSE`, `5MB` limit, `application/pdf` MIME restriction; reads scoped to `<retailer_id>/*` or `is_admin_staff()`; writes scoped to `SUPER_ADMIN` / `ACCOUNTS_EXECUTIVE`.
- **Security Risks / Residual Notes:**
  1. Signed URLs are bearer credentials during their 300s TTL (keep TTL short and never persist signed URLs).
  2. `invoices_admin_insert` / `invoices_admin_update` allow `SUPER_ADMIN` / `ACCOUNTS_EXECUTIVE` to write within `invoices` bucket; `admin_attach_invoice_pdf` enforces that attached paths match `<retailer_id>/%.pdf`.

---

## 6. Exact Actions Requiring Owner Approval Before Execution

1. **Approve creation of 3 missing Admin dev accounts** (`ACCOUNTS_EXECUTIVE`, `DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR`) in Supabase Auth + `public.profiles` + `public.user_roles`.
2. **Approve configuring 2 Supabase Auth Test Phone Numbers + OTPs** (and creating 2 disposable `APPROVED` QA retailers: `QA Retailer A` and `QA Retailer B`) for cross-retailer RLS & Storage QA.
3. **Approve seeding 1 disposable un-invoiced QA order** (`YM-QA-UNINVOICED-01` + `order_items`) on `QA Retailer A` to execute live Test B (invoice generation + duplicate prevention) without touching existing customer orders or invoices.
