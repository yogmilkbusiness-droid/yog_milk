# YOG MILK — Phase 5.2.2 Issues & Recommendations (`ISSUES_AND_RECOMMENDATIONS.md`)
*Date: 1 December 2026*

---

| Issue ID | Severity | Affected Object / Area | Exact Problem | Reproduction / Evidence | Recommended Correction | Blocks Production? |
|---|---|---|---|---|---|---|
| **ENV-001** | **HIGH** | Local Validation Environment | `supabase`, `docker`, and `psql` are not installed on the host machine, preventing execution of migrations, `01_database_verification_suite.sql`, and `02_concurrency_two_session_tests.md`. | `Get-Command supabase, docker, psql` returned `NOT INSTALLED`. | Install Docker Desktop, Supabase CLI, and PostgreSQL client (`psql`), then run `supabase start`, `supabase db reset`, and both test suites. | **YES** |
| **INT-001** | **HIGH** | Edge Functions (Razorpay, FCM, MSG91) | Provider Edge Functions (HMAC-SHA256 Razorpay webhook verification, FCM HTTP v1 dispatch, MSG91 Send SMS Hook) are not yet implemented in `supabase/functions/`. | `supabase/functions/` does not exist yet. | Implement and test Edge Functions in a development Supabase project using server-only secrets. | **YES** |
| **CFG-001** | **MEDIUM** | `public.business_settings` (`id = 1`) | Legal entity name, FSSAI number, address, phone, and email currently hold `PENDING_CONFIGURATION` placeholders. | `20261201000900_phase_5_2_hardening.sql` lines 600–607. | Populate verified owner-supplied details via Admin `/settings` or `SUPER_ADMIN` SQL before launch. | **YES** |
| **BIZ-001** | **LOW** | Cancellation Refund Policy | Automatic vs manual refund execution for cancelled `PAID`/`PARTIALLY_PAID` orders remains an open business decision (currently retains settled amount and exposes `refundable_amount` for `record_payment_refund()`). | `cancel_order_atomic()` in `000900`. | Confirm refund policy with business stakeholders prior to go-live. | **NO** (safe manual default) |
