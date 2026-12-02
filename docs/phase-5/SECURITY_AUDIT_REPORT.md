# YOG MILK — Security Audit & Hardening Report (`SECURITY_AUDIT_REPORT.md`)
*Date: 1 December 2026 | Phase 5.1 Hardened Baseline*

---

## 1. Authentication, RBAC & Identity
- **Retailer Identity:** Phone + OTP via Supabase Auth (`+91` E.164) + MSG91 Send SMS Hook. OTPs are never stored in `public` tables.
- **Admin Staff Identity:** Email/Password via Supabase Auth, mapped to `public.user_roles` (`SUPER_ADMIN`, `DISPATCH_COORDINATOR`, `ACCOUNTS_EXECUTIVE`, `WAREHOUSE_SUPERVISOR`).
- **Identity Authority:** Every RPC and RLS policy derives identity exclusively from `auth.uid()`.

## 2. Table-by-Table RLS & Column Protection (24/24 Tables Protected)
See [RLS_SECURITY_MATRIX.md](file:///d:/FreeLancing/YOG milk/YOG_MILK/docs/phase-5/RLS_SECURITY_MATRIX.md).
- **Document Verification Lock (C1):** `retailer_documents_insert_own` + `trg_protect_retailer_document_verification` enforce `status = 'PENDING_REVIEW'`, `verified_at IS NULL`, `verified_by IS NULL` for retailer inserts and block all retailer updates to verification columns. Only `admin_verify_retailer_document()` can verify/reject.
- **Notification Column Lock (C2):** `trg_protect_notification_columns` blocks non-admin updates to `title_*`, `body_*`, `recipient_*`, `priority`, `category`, `reference_id`, `action_route`. Retailers mark read via `mark_notification_read()` / `mark_all_notifications_read()`.
- **No Unrestricted `USING (true)`:** All `SELECT` policies on `ordering_schedules`, `ordering_schedule_exceptions`, and `business_settings` require `auth.uid() IS NOT NULL`. Broadcast notifications require `public.is_approved_retailer()` or `public.is_admin_staff()`.

## 3. `SECURITY DEFINER` & `pgcrypto` Hardening (C6)
- All application `SECURITY DEFINER` functions set `SET search_path = ''` and fully qualify `public.*` / `pg_catalog.*`.
- `public.sha256_hex(TEXT)` dynamically resolves whichever schema (`public` or `extensions`) hosts `pgcrypto`'s `digest(bytea, text)`.
- Internal helpers (`write_audit_log`, `sha256_hex`, `recompute_order_payment_totals`, trigger functions) are revoked from `PUBLIC`, `anon`, and `authenticated`.
- `process_razorpay_payment_event()` is restricted strictly to `service_role`.

## 4. Hash-Chained Audit Logging (C5)
- `write_audit_log()` serializes concurrent appends with `pg_advisory_xact_lock(90421001)` and hashes a canonical JSONB payload of `seq_num`, `previous_hash`, `actor_user_id`, `actor_name`, `actor_role`, `action_type`, `action_label`, `target_entity_type`, `target_entity_id`, `before_state`, `after_state`, `reason`, and UTC `created_at`.
- `verify_audit_log_chain()` (`SUPER_ADMIN` only) validates the entire chain from `GENESIS`.
- **Limitation:** Hash-chaining detects post-hoc tampering within DB records, but a `postgres` superuser or infrastructure administrator with direct host access could bypass triggers.

## 5. Findings & Residual Risks

| Severity | Finding / Risk | Status |
|---|---|---|
| **CRITICAL** | `retailer_documents` self-verification on `INSERT` | **FIXED** (C1) |
| **CRITICAL** | `write_audit_log()` callable by `PUBLIC`/`authenticated` | **FIXED** |
| **CRITICAL** | Payment overwrite & Rule 4.4 bypass on `PARTIALLY_PAID` | **FIXED** |
| **HIGH** | `notifications` content/recipient mutable by retailer | **FIXED** (C2) |
| **HIGH** | Dual order/delivery state machine & deadlock-prone lock order | **FIXED** (C3) |
| **HIGH** | Cancellation missing `delivery_status_history` | **FIXED** (C4) |
| **MEDIUM** | `pgcrypto` schema assumption (`public.digest`) | **FIXED** (C6) |
| **MEDIUM** | Runtime SQL test suite not yet executed (CLI/Docker absent locally) | **OPEN — MUST RUN BEFORE PROD** |
| **LOW** | Client-supplied `Content-Type` header on Storage uploads | **RESIDUAL RISK** |
