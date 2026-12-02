# YOG MILK — Testing & Acceptance Standards

---

## 1. Global Verification Gate (Per Task)

Every task (`YM-XXX`) must pass before being marked `COMPLETED`:
1. **Admin (`yog_milk_admin`):** `npm run typecheck`, `npm run lint`, and `npm run build` exit `0`.
2. **Database (`supabase/`):** Any migration applied cleanly to `yog-milk-development`; RLS & role-by-role checks verified without weakening security; `verify_audit_log_chain()` remains valid.
3. **Flutter (`yog_milk_retailer`):** `flutter analyze` and `flutter test` pass on host environment.
4. **No Mock Fallbacks:** Live-connected modules must surface database/network errors with Retry, never silently falling back to `lib/mock/*`.

---

## 2. Module Acceptance Criteria

- **Authentication & RBAC (Admin):** Unauthenticated users redirect `307` to `/login`; `SUPER_ADMIN`, `ACCOUNTS_EXECUTIVE`, `DISPATCH_COORDINATOR`, `WAREHOUSE_SUPERVISOR` see only permitted actions; inactive roles are signed out.
- **Retailer Management:** Invalid/missing UUID renders **Not Found**; scoped tabs load only the selected retailer's records; document previews use 300s private signed URLs; profile updates use `admin_update_retailer_profile` and write `audit_logs` + `retailer_timeline_events` (`category = 'SECURITY'`).
- **Catalog (`YM-009`):** Categories & products CRUD persists in PostgreSQL; images upload to `product-images` bucket; `WAREHOUSE_SUPERVISOR` & `SUPER_ADMIN` permitted, other roles read-only.
- **Schedule (`YM-010`):** Recurring schedule & exceptions control `is_ordering_window_open()` consistently across Admin & Flutter.
- **Orders / Deliveries / Payments / Invoices (`YM-011`–`YM-014`):** Independent Status Triad maintained; COD `record_manual_payment` clears `has_pending_payment_block`; Non-GST invoices enforce `is_gst_exempt = TRUE`.
