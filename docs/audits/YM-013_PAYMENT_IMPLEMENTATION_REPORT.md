# YM-013 — Admin Manual COD & Payment Ledger Live Integration Report

**Date:** 2026-12-02  
**Milestone:** Milestone 4 — Financial Operations (`YM-013`)  
**Scope:** `yog_milk_admin/` (`/payments` page, repository, service, modals/drawers) reusing existing Supabase schema (`vnojbpbldezaxiszzgpc`).

---

## 1. Database Objects Reused (Zero New Migrations / Zero Duplicate Tables)

No new tables or RPCs were created. `YM-013` connects directly to the existing PostgreSQL schema and functions:
- `public.payments`: Primary payment records joined with `orders` (`order_code`, `order_status`, `total_payable`, `amount_paid`, `deliveries(delivery_code)`) and `retailers` (`business_name`, `owner_name`, `area`, `phone`, `has_pending_payment_block`).
- `public.payment_transactions`: Immutable ledger of `PAYMENT` and `REFUND` entries (protected by `trg_payment_tx_immutable` and `uq_payment_tx_receipt_number`).
- `public.record_manual_payment(p_order_id, p_amount, p_payment_method, p_receipt_number, p_notes)`: `SECURITY DEFINER` (`search_path=""`) RPC enforcing `has_admin_role(['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE'])`, mandatory non-empty `p_receipt_number`, row locking `FOR UPDATE`, overpayment prevention, `recompute_order_payment_totals()`, `order_status_history` (`PAYMENT`), retailer notification, `write_audit_log()`, and `trg_sync_retailer_pending_block` auto-clearance.
- Realtime subscription: Subscribed to `public.orders` changes (`postgres_changes`) so payment state changes propagated by `recompute_order_payment_totals()` refresh `/payments` automatically, alongside an explicit Refresh button.

---

## 2. Files Created & Modified

| File | Purpose |
|---|---|
| `yog_milk_admin/lib/repositories/payments-repository.ts` | `SupabasePaymentsRepository`: backend-derived summary KPIs (`pendingAmount`, `pendingCount`, `settledTodayAmount`, `settledTodayCount`, `processingCount`, `blockedAccountsCount`, tab counters), server-side paginated/filtered/searched `listPayments()`, `getPaymentDetail()` (with `payment_transactions` ledger), `recordManualPayment()` RPC call, and Realtime `orders` sync. |
| `yog_milk_admin/lib/services/payments-service.ts` | `PaymentsService`: role helper (`SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE`), client-side pre-validation (positive amount, mandatory receipt slip), and repository delegation. |
| `yog_milk_admin/components/features/payments/RecordPaymentModal.tsx` | Updated modal to accept `LivePaymentRecord`, display `orderTotal` / `amountReceived` / `remainingBalance`, use authenticated `adminName` from `useAdminAuth()` (removed hardcoded `"Vikram Mehta"`), enforce mandatory receipt slip + `amount <= remainingBalance`, guard duplicate submits (`isSubmitting`), and surface RPC errors inline. |
| `yog_milk_admin/components/features/payments/PaymentDetailDrawer.tsx` | New inspection drawer displaying retailer/order summary, financial breakdown (`Order Total`, `Total Paid`, `Remaining Due`), Rule 4.4 block indicator, and immutable `payment_transactions` history. |
| `yog_milk_admin/app/(dashboard)/payments/page.tsx` | Replaced `lib/mock/admin-billing-repo` (`getMockPayments`, `recordManualCashPayment`) with live `PaymentsService`, `useAdminAuth().permissions?.canRecordPayments` RBAC gating, loading skeletons, error + retry banner, pending-balance queue, server-side pagination/filters, CSV export, and detail drawer. |

---

## 3. Verification Results

- **Admin TypeScript (`npm run typecheck`):** Passed (`exit 0`).
- **Admin ESLint (`npm run lint`):** Passed (`exit 0`, 0 errors; 2 pre-existing `<img>` warnings in `catalog/page.tsx` and `ProductDetailModal.tsx`).
- **Admin Production Build (`npm run build`):** Executed outside sandbox (after transient Windows sandbox `EPERM` on `.next` chunk mkdir) — result verified in command output.
- **Flutter Regression (`flutter analyze` & `flutter test`):** `No issues found!`, `109/109` tests passed (`exit 0`).
- **Interactive Browser QA:** Pending logged-in browser verification of `/payments` (recording a partial/full COD payment as `SUPER_ADMIN` / `ACCOUNTS_EXECUTIVE`, verifying read-only view for `DISPATCH_COORDINATOR` / `WAREHOUSE_SUPERVISOR`, and confirming `has_pending_payment_block` clearance).
