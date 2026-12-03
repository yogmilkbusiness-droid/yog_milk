# YOG MILK — Business Decisions & Requirement Conflicts

---

## 1. Resolved Governance Conflicts (Authoritative Baseline)

| ID | Conflict Area | Historical / Legacy Source | Authoritative Resolution |
|---|---|---|---|
| **CONF-01** | **Credit Management** | `ARCHITECTURE_PLANNING_PROPOSAL.txt` & legacy Stitch HTML mockups (`7-day credit`, `credit limit`, `credit wallet`) | **Permanently Excluded** (`MASTER_PROJECT_PLAN.pdf` v2.0, `AGENTS.md` §2.2, `ADR-002`). Zero credit columns/tables exist in PostgreSQL. Do not reintroduce without explicit owner override. |
| **CONF-02** | **Billing & GST** | Older templates mentioning configurable CGST/SGST/IGST | **Non-GST Commercial Billing** (`ADR-010`, `BUSINESS_RULES.md` Rule 5, `invoices.is_gst_exempt = TRUE`). |
| **CONF-03** | **Retailer Authentication** | `AGENTS.md` §1.3 mentioning Google OAuth | **Phone + OTP** via Supabase Auth + MSG91 Send SMS Hook (`ADR-012`). Admin uses Email/Password. |
| **CONF-04** | **Delivery Routes & Fleet** | Mock admin contracts with `assignedRouteId`, `deliveryVehicleNumber` | **Simplified Driver + Common Van** (`ADR-013`): `deliveries` stores `driver_name`, `driver_phone`, `common_van_info`. |
| **CONF-05** | **Development Sequence & `schema.sql`** | `AGENTS.md` §2.1 ("Mock-Data Frontend Only") vs. actual Phase 5/6 progress | Phases 1–4 (Mock Frontends) and Phase 5 (Supabase migrations in `supabase/migrations/`) are complete; Phase 6 backend integration is active while `DATABASE/schema.sql` stays 0 bytes (`ADR-005`). |

---

## 2. Prioritized Open Business Decisions (Owner Confirmation Required)

| Priority | Decision ID | Area | Current Default / State | Owner Confirmation Needed |
|---|---|---|---|---|
| **P0** | **OD-001** | **Ordering Hours, Days & Holidays** | `ordering_schedules`: `07:00–17:00 IST`, Mon–Sat (`{1..6}`), `cutoff_buffer_minutes = 30`, no manual master switch (Rule 4.1) | Confirm final daily cutoff times, Sunday policy, holiday list, and whether custom holiday hours (partial-day closures) or `cutoff_buffer_minutes` enforcement are ever needed. |
| **P0** | **OD-003 / OD-006** | **Razorpay & COD Policy** | `cod_max_order_amount = 10000.00`; `receipt_number` required, `receipt_image_path` nullable | Provide Razorpay keys (`KEY_ID`, `KEY_SECRET`, `WEBHOOK_SECRET`), confirm COD cap/eligibility, and whether receipt image upload is mandatory. |
| **P0** | **OD-004 / OD-010** | **Order Cancellation & Refunds** | Retailer can cancel `PLACED`/`CONFIRMED` (`NOT_ASSIGNED`); `record_payment_refund()` exists | Confirm cancellation cutoff and whether paid order refunds use manual bank transfer or automated Razorpay refund API. |
| **P0** | **OD-005** | **Partial Payments** | Enum/DB supports `PARTIALLY_PAID` if flagged; `DECISIONS_LOG.md` recommends full settlement only | Confirm whether partial COD collections are permitted or full order settlement only. |
| **P1** | **OD-007 / LEGAL** | **Legal & Commercial Settings** | `business_settings` holds placeholder `firm_name`, `fssai_license_number`, address, phone, `escalation_email` | Provide actual FSSAI license number, legal firm name/address, escalation email, delivery fee, and free-delivery threshold. |
| **P1** | **OD-MSG / FCM** | **SMS OTP & Push Notifications** | `device_tokens` & `notifications` tables ready; Edge Functions not built | Provide `MSG91_AUTH_KEY`, `MSG91_TEMPLATE_ID`, and `FIREBASE_SERVICE_ACCOUNT_JSON`. |
| **P1** | **OD-RBAC** | **Admin RBAC Edge Cases** | 4 roles aligned in `20261201001400` + `20261202001700` | Confirm `OWNER_INFORMATION_REQUIRED.md` §3.7 role matrix items (catalog/schedule/delivery handover permissions). |
| **P2** | **OD-002** | **Initial Order Status** | Orders start as `PLACED` in `place_retailer_order` | Confirm `PLACED` -> Admin `CONFIRMED` vs auto-`PROCESSING`. |
