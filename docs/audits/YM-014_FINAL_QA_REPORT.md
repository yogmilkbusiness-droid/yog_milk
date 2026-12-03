# YM-014 — Final QA & Acceptance Report

**Date:** 2026-12-02  
**Milestone:** `YM-014` — Admin Non-GST Invoice Management  
**Target Environment:** `yog_milk_admin` (`http://localhost:3000`, Next.js `14.2.20`), Chrome `158.0.8127.37` via CDP (`http://127.0.0.1:9222`, `%TEMP%\yogmilk-qa-profile`), `yog-milk-development` (`vnojbpbldezaxiszzgpc`)

---

## 1. Browser Connection & Environment
- **CDP Connection:** Connected directly via Playwright `connectOverCDP("http://127.0.0.1:9222")` to the dedicated QA Chrome instance (`Chrome/158.0.8127.37`), without touching the user's default Chrome profile or launching a competing browser.
- **Note on Built-in Browser Subagent:** The built-in `chrome_devtools` MCP subagent was hardcoded to look for `C:\Users\darsh\AppData\Local\Google\Chrome\User Data\DevToolsActivePort`; CDP over port `9222` resolved the connection cleanly.
- **Authenticated Session:** `http://localhost:3000/invoices` loaded directly with an authenticated `SUPER_ADMIN` session (`Bills & Invoices (Non-GST)`).

---

## 2. Test Cases Summary (Honest Status Breakdown)

| Test Case | Status | Details & Evidence |
|---|---|---|
| **Test A — Invoice Management Page** | **PASS** | Live Supabase KPIs (`₹6300.00` total, `₹4550.00` collected, `₹1750.00` outstanding), 6 live rows, search (`INV-2026-02005` -> 1 matching row), status tabs (`Paid`, `All Invoices`), sort (`amount_desc`/`newest`) verified with 0 console errors, 0 page errors, 0 failed network requests. |
| **Test B — Invoice Generation & Duplicate Prevention** | **PARTIAL / BLOCKED** | `+ Generate Invoice` modal opened and queried Supabase, reporting `"All eligible orders are invoiced"`. Creating a *brand-new* invoice from an un-invoiced order could not be triggered without creating/modifying order rows; idempotent duplicate prevention is verified via `orders_id_unique` + `admin_generate_invoice_for_order` unit test. |
| **Test C — Historical Invoice Calculations** | **PASS** | `INV-2026-02005` (`YM-2026-010005`): `Subtotal ₹1000.00` + `Delivery ₹50.00` = `Total ₹1050.00`, `Amount Paid ₹1050.00`, `Balance Due ₹0.00`. |
| **Test D — PDF Generation, Archival & Signed Retrieval** | **PASS** | `Archive PDF` uploaded `%PDF-` vector PDF to private `invoices` bucket, `admin_attach_invoice_pdf` succeeded (`PDF Archived` badge visible), and `Download PDF` fetched `200 OK` (`application/pdf`, `%PDF-`, `token=` signed URL). Zero GST/HSN terms. |
| **Test E — Historical Invoice Integrity** | **PASS (Verified by Schema + Mapping)** | `invoice_items` & `supplier_snapshot`/`retailer_snapshot` store historical snapshots independent of live `products` / `retailers` edits (`4/4` unit tests). |
| **Test F — Payment Transaction Display** | **PASS** | Modal displayed `Linked Payment Transactions (Read-Only · 1)` (`PAYMENT · ONLINE · pay_conc_1`) without mutating payment ledger. |
| **Test G — RBAC & Cross-Retailer Security** | **PARTIAL / BLOCKED** | Unauthenticated (`anon`) requests rejected: `invoices` (`401 / 42501`), `admin_generate_invoice_for_order` (`401 / 42501`), `admin_attach_invoice_pdf` (`401 / 42501`), private `invoices` storage (`400`). Multi-role Admin (`ACCOUNTS_EXECUTIVE`, `DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR`) and cross-retailer (Retailer A vs Retailer B) interactive tests remain **BLOCKED** pending non-Super-Admin test accounts (`TD-004`). |
| **Automated Unit, Build & Flutter Regression** | **PASS** | `tests/invoices.test.ts` (**4/4**), `npm run typecheck`, `npm run lint`, `npm run build` (18/18 routes), `flutter analyze` (0 issues), `flutter test` (**109/109**). |

**Aggregate Counts:** **6 Passed**, **0 Failed**, **2 Partially Blocked (Test B live un-invoiced order; Test G multi-role/cross-retailer accounts `TD-004`)**, **0 Not Tested**.

---

## 3. Defects Discovered & Fixed
1. **PostgreSQL `42883` (`404`) on `admin_attach_invoice_pdf` & `admin_generate_invoice_for_order`:**
   - **Root Cause:** Migration `20261202002200` called `public.write_audit_log(...)` with 7 arguments instead of the 10-argument signature `(p_actor_id, p_actor_name, p_actor_role, p_action_type, p_action_label, p_target_type, p_target_id, p_before, p_after, p_reason)`.
   - **Fix Applied:** Added and pushed forward-only migration `supabase/migrations/20261202002300_fix_invoice_rpc_audit_log_signature.sql`. Re-verified `Archive PDF` + signed `Download PDF` in browser with 0 errors.
2. **`PENDING_CONFIGURATION` Placeholders Displayed in Invoice Preview/PDF:**
   - **Root Cause:** Dev `business_settings` rows contain `"PENDING_CONFIGURATION"` placeholder strings.
   - **Fix Applied:** Added `cleanConfigStr()` in `yog_milk_admin/lib/repositories/invoices-repository.ts` so unconfigured placeholders render cleanly as `"Not Configured"` / omitted from customer-facing PDFs.
3. **Order-to-Invoice Link & Popup-Safe Signed Download (Fixed in prior QA pass):**
   - Linked `order.invoiceNumber` in `OrderDetailStatusDialog.tsx` to `/invoices?search=...` and replaced async `window.open` with an `<a download>` trigger.

---

## 4. Screenshots Captured
- `ym014_invoices_page.png` and `ym014_invoice_preview.png` saved in conversation artifact directory.

---

## 5. Final Acceptance Decision
- **Technical Implementation, Live Admin `/invoices` Browser Flow, PDF Generation & Private Storage:** **PASSED**
- **Multi-Role RBAC & Cross-Retailer Interactive Sign-Off:** **BLOCKED (`TD-004` — requires `ACCOUNTS_EXECUTIVE`, read-only Admin, and Retailer A/B test credentials)**
