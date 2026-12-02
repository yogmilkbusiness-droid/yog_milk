# YOG MILK — Stage 5B: Unresolved Business Decisions & Conflicts Register
*Items Requiring Client / Product Owner Confirmation Prior to Production Deployment*
*Date: 30 November 2026*

---

## 1. Architectural Conflicts Resolved by Governance Hierarchy

| Conflict ID | Conflict Description | Authoritative Resolution Applied in Phase 5 | Reference |
|---|---|---|---|
| **CONF-01** | Legacy blueprint (`ARCHITECTURE_PLANNING_PROPOSAL.txt`) & external prompt templates mention 7-day credit limits, credit wallets, and credit ledgers, whereas Master Plan v2.0 & `AGENTS.md` strictly prohibit all credit features. | **Zero credit tables, columns, or functions** will be created in Phase 5. Master Plan v2.0 & ADR-002 take absolute precedence. | ADR-002, `AGENTS.md` §2.2 |
| **CONF-02** | External prompt templates mention GST tax breakdowns, whereas `BUSINESS_RULES.md` & both frontends implement Non-GST agricultural dairy billing. | **Zero GSTIN/HSN/CGST/SGST/IGST columns** will be created. Non-GST Commercial Invoices only. | ADR-010, Rule 4.5 |
| **CONF-03** | Historical docs mention Google Sign-In for retailers, whereas Phase 4 implemented Phone + OTP (MSG91 + Supabase Auth). | **Phone + OTP via Supabase Auth (`+91` E.164)** is the sole retailer auth flow. Staff Admin uses Email/Password Supabase Auth. | ADR-012 |
| **CONF-04** | Admin TypeScript contracts still carry optional legacy `assignedRouteId` / `deliveryVehicleNumber` fields, whereas ADR-013 removed routes/van-fleet overhead. | Database `deliveries` table stores **only** `driver_name`, `driver_phone`, and `common_van_info`. No `routes` or `vehicles` tables. | ADR-013 |

---

## 2. Open Business Decisions (From `DECISIONS_LOG.md` & Frontend Audit)

These operational parameters are implemented with **recommended safe defaults** in the SQL functions/settings so the database works end-to-end, and can be adjusted in `business_settings` or `ordering_schedules` without schema changes:

| Decision ID | Domain | Open Question | Phase 5 SQL Default Implemented |
|---|---|---|---|
| **OD-001** | Schedule | Exact recurring ordering hours and weekdays. | `07:00 – 17:00 IST`, Mon–Sat (`[1,2,3,4,5,6]`) in `ordering_schedules`. |
| **OD-002** | Order Flow | Initial order status: `PLACED` vs auto-`PROCESSING`. | Starts as `PLACED`; Admin advances to `CONFIRMED` / `PROCESSING`. |
| **OD-003** | COD Scope | Maximum COD order cap per order. | Configurable `cod_max_order_amount` in `business_settings` (default `10000.00`, nullable to disable cap). |
| **OD-004** | Cancellation | Whether cancelling an unpaid order immediately releases Rule 4.4 block. | **Yes** — cancelling voids the `PENDING` payment and clears `has_pending_payment_block` if no other pending orders exist. |
| **OD-005** | Partial Payment | Whether partial cash payments are supported initially. | Enum supports `PARTIALLY_PAID`, but `record_manual_payment` defaults to full settlement unless partial flag is enabled. |
| **OD-006** | COD Proof | Mandatory receipt/voucher number vs optional image. | `receipt_number` is required text in `record_manual_payment`; `receipt_image_path` nullable for future Storage upload. |
| **OD-007** | Invoice Legal | Final legal supplier name, plant address, and FSSAI number. | Stored dynamically in `business_settings` (`YOG MILK DAIRY PRODUCTS PVT. LTD.`, FSSAI `11524022000189`). |
| **OD-008** | Delivery Charge | Exact free-delivery threshold & flat fee (Flutter seed shows ₹58/₹50 fee and ₹0 over ₹3,000). | Stored dynamically in `business_settings` (`delivery_fee = 50.00`, `free_delivery_threshold = 3000.00`). |
| **OD-009** | Onboarding | Whether FSSAI number is mandatory or optional during retailer registration. | Nullable in `retailers` (`fssai_number TEXT`), configurable in `retailer_documents` verification. |
| **OD-010** | Cancellation Window | Up to which `order_status` a retailer can self-cancel an order (`PLACED` only vs `CONFIRMED`). | Retailer self-cancel allowed only when `order_status IN ('PLACED', 'CONFIRMED')` and `delivery_status = 'NOT_ASSIGNED'`. |
