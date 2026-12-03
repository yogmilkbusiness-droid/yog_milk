# YM-014 — Final QA & Acceptance Report (Provisioning & Execution)

**Date:** 2026-12-02  
**Milestone:** `YM-014` — Admin Non-GST Invoice Management  
**Target Environment:** `yog-milk-development` (`vnojbpbldezaxiszzgpc`, `ACTIVE_HEALTHY`, `ap-northeast-1`), `yog_milk_admin` (`http://localhost:3000`), Chrome `158.0.8127.37` via CDP (`http://127.0.0.1:9222`)

---

## 1. Project & Environment Verification (Phase 0)
- **Linked Supabase Project:** Confirmed via `npx supabase projects list` -> `vnojbpbldezaxiszzgpc` (`yog-milk-development`, `linked: true`, `ACTIVE_HEALTHY`).
- **Workspace `.env.local` Keys:** Contains only `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`, `NEXT_PUBLIC_SUPABASE_ANON_KEY`, `NEXT_PUBLIC_SITE_URL`. **No `SUPABASE_SERVICE_ROLE_KEY` or Supabase Auth Admin API credential is present in the workspace.**
- **Existing Data Intact:** 2 `SUPER_ADMIN` rows in `user_roles`, 6 `APPROVED` concurrency retailer fixtures (`CONC Shop 1`–`6`), 6 `orders`, 6 `invoices`, 6 `invoice_items`, 6 `payments`, 7 `payment_transactions`.

---

## 2. QA Accounts Created or Reused (Phase 1)
- **Reused:** `Aman Surywanshi` (`7ed97adc-b1f7-4d73-8e92-9caa76c8b086`, `SUPER_ADMIN`, active) via the authenticated QA Chrome session.
- **Not Created (`BLOCKED`):**
  - `YM QA Accounts Executive` (`ACCOUNTS_EXECUTIVE`): **BLOCKED**
  - `YM QA Dispatch Coordinator` (`DISPATCH_COORDINATOR`): **BLOCKED**
  - `YM QA Warehouse Supervisor` (`WAREHOUSE_SUPERVISOR`): **BLOCKED**
- **Exact Blocker:** No `SUPABASE_SERVICE_ROLE_KEY` or Supabase MCP server is available in the environment to call `supabase.auth.admin.createUser(...)`, and direct arbitrary `auth.users` / application-table insertion is prohibited.

---

## 3. Test Phone Configuration Results (Phase 2)
- **Retailer QA A & Retailer QA B:** **BLOCKED**
- **Exact Blocker:** Remote Supabase Auth Phone Test Numbers & OTPs require Supabase Dashboard configuration or Management API / `service_role` access (`supabase/config.toml` cannot be blindly pushed via `supabase config push` without risking overwriting remote Auth settings).

---

## 4. Retailer A / B Isolation Test Results (Phase 3)

| Test Case | Status | Evidence / Reason |
|---|---|---|
| Retailer A reads its own invoice | **BLOCKED** | Requires Retailer A OTP session (Phase 2 blocked) |
| Retailer B reads its own invoice | **BLOCKED** | Requires Retailer B OTP session (Phase 2 blocked) |
| Retailer A reads Retailer B invoice | **BLOCKED** | Requires Retailer A & B OTP sessions |
| Retailer B reads Retailer A invoice | **BLOCKED** | Requires Retailer A & B OTP sessions |
| Retailer A reads Retailer B `invoice_items` | **BLOCKED** | Requires Retailer A & B OTP sessions |
| Retailer B reads Retailer A `invoice_items` | **BLOCKED** | Requires Retailer A & B OTP sessions |
| Retailer A obtains Retailer B PDF signed URL | **BLOCKED** | Requires Retailer A & B OTP sessions |
| Retailer B obtains Retailer A PDF signed URL | **BLOCKED** | Requires Retailer A & B OTP sessions |

*(Note: Policy inspection confirms `invoices_select_own_or_admin`, `invoice_items_select_own_or_admin`, and `invoices_read_own_or_admin` enforce `retailer_id = current_retailer_id() OR is_admin_staff()`.)*

---

## 5. Admin Role Authorization Results (Phase 6)

| Role | Access / Action Tested | Status | Result |
|---|---|---|---|
| **`SUPER_ADMIN`** | `/invoices` page, detail preview, `admin_generate_invoice_for_order`, `admin_attach_invoice_pdf`, `invoices` bucket write & signed URL | **PASS** | Live browser QA & RPC checks succeeded (`0` console/network errors) |
| **`ACCOUNTS_EXECUTIVE`** | UI + RPC + Storage write | **BLOCKED** | Missing `service_role` / Auth Admin API to provision account |
| **`DISPATCH_COORDINATOR`** | UI + RPC + Storage denial | **BLOCKED** | Missing `service_role` / Auth Admin API to provision account (`InvoicesService.canManageInvoices` unit test = `false`) |
| **`WAREHOUSE_SUPERVISOR`** | UI + RPC + Storage denial | **BLOCKED** | Missing `service_role` / Auth Admin API to provision account (`InvoicesService.canManageInvoices` unit test = `false`) |
| **Unauthenticated (`anon`)** | `invoices` table, `admin_generate_invoice_for_order`, `admin_attach_invoice_pdf`, `invoices` storage | **PASS** | Rejected: `401 / 42501` on table & RPCs; `400` on private storage |

---

## 6. Disposable QA Order & Invoice Generation Results (Phases 4 & 5)
- **Phase 4 (Create 1 un-invoiced order `YM-QA-UNINVOICED-01` via supported workflow):** **BLOCKED**
  - **Exact Reason:** Inspected all `INSERT INTO public.orders` paths (`20261202002100_order_idempotency_key.sql`). The only supported order-creation RPC is `place_retailer_order()`, which atomically inserts `invoices` and `invoice_items` in the same transaction. Phase 4 forbids disabling triggers, modifying `place_retailer_order()`, deleting existing invoices, or bypassing business rules.
- **Phase 5 (`admin_generate_invoice_for_order` on brand-new un-invoiced order as `SUPER_ADMIN` & `ACCOUNTS_EXECUTIVE`):** **BLOCKED** (dependent on Phase 4 + `ACCOUNTS_EXECUTIVE` provisioning).
- **Phase 5 (`SUPER_ADMIN` Duplicate-Generation Prevention):** **PASS**
  - Called `admin_generate_invoice_for_order('c92694a8-4529-4894-ad20-fb3940392e4d')` (`YM-2026-010005`, already invoiced as `INV-2026-02005`) as `SUPER_ADMIN` -> returned `HTTP 200` `{ "success": true, "invoice_id": "15fe9752-f889-4bf6-bf72-cbdd7a10c10d", "already_exists": true, "invoice_number": "INV-2026-02005" }`. Zero duplicate invoice created.

---

## 7. PDF Storage, Signed URL & Expired Signed URL Results (Phases 3 & 5)
- **PDF Generation & Private Storage Archival (`SUPER_ADMIN`):** **PASS** — `Archive PDF` uploaded `%PDF-` vector PDF to `invoices/e3394d0c-d2da-46a0-95da-44084b9388b8/INV-2026-02005.pdf`, `admin_attach_invoice_pdf` persisted `pdf_storage_path`, and `PDF Archived` badge rendered.
- **Valid Signed URL Retrieval (`expiresIn = 300`):** **PASS** — Returned `HTTP 200`, `content-type: application/pdf`, `%PDF-`, `token=` present.
- **Expired Signed URL Rejection (`expiresIn = 1`, fetched after 2.5s):** **PASS** — Returned `HTTP 400`, `{"statusCode":"400","error":"InvalidJWT","message":"\"exp\" claim timestamp check failed","code":"InvalidJWT"}`.

---

## 8. Build & Regression Test Results (Phase 7)
- `npx tsx --test tests/invoices.test.ts`: **PASS** (`4/4` tests passed, `exit 0`)
- `npm run typecheck`: **PASS** (`exit 0`)
- `npm run lint`: **PASS** (`exit 0`, 2 pre-existing `<img>` warnings in `catalog/page.tsx` and `ProductDetailModal.tsx`)
- `npm run build`: **PASS** (`exit 0`, 18/18 routes compiled)
- `flutter analyze`: **PASS** (`No issues found!`, `exit 0`)
- `flutter test`: **PASS** (`109/109` tests passed, `exit 0`)

---

## 9. QA Data Created / Modified (Phase 8)
- **Zero Auth users, retailers, orders, or invoices created or deleted.**
- **1 existing invoice PDF archived during live browser QA:** `e3394d0c-d2da-46a0-95da-44084b9388b8/INV-2026-02005.pdf` attached to `INV-2026-02005` (`pdf_storage_path` updated cleanly via `admin_attach_invoice_pdf` with audit log entry `INVOICE_PDF_ATTACHED`).

---

## 10. Outstanding Owner Decisions & Next Unblockers
1. To execute multi-role Admin & Retailer A/B live tests, either:
   - Provide `SUPABASE_SERVICE_ROLE_KEY` in a temporary non-committed session/script (or create the 3 Admin users + 2 Test Phone OTPs in Supabase Dashboard -> Authentication).
2. To test `admin_generate_invoice_for_order()` on an un-invoiced order, explicitly approve either a one-time SQL seed of 1 un-invoiced QA order or confirm that `place_retailer_order()` automatic invoice creation is the sole production path (making `admin_generate_invoice_for_order()` a defensive backfill/recovery RPC).

---

## 11. Final `YM-014` Acceptance Recommendation
- **Technical Implementation, `SUPER_ADMIN` Browser Workflow, Non-GST PDF, Signed Storage & Expiry, Idempotent Duplicate Guard, Build & Regression:** **PASS**
- **Multi-Role Admin (`ACCOUNTS_EXECUTIVE` / `DISPATCH_COORDINATOR` / `WAREHOUSE_SUPERVISOR`) & Retailer A/B Isolation Live Execution:** **BLOCKED (Environment Provisioning — No `service_role` / Auth Admin API access)**
- **Recommendation:** Accept `YM-014` technical implementation and `SUPER_ADMIN` live verification, and run the remaining multi-role/Retailer A-B smoke checks once QA credentials are provisioned in Supabase Dashboard.
