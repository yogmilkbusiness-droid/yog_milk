# YOG MILK — Stage 5B: End-to-End Business Workflows
*Verified Domain State Machines & Transactional Flows*
*Date: 30 November 2026*

---

## 1. Retailer Onboarding & Phone + OTP Auth Workflow (ADR-012)

1. **OTP Request:** Retailer enters 10-digit Indian mobile number on `WelcomeScreen` → Supabase Auth `signInWithOtp(phone: '+91...')` → Supabase Send SMS Hook calls **MSG91**.
2. **OTP Verification:** Retailer enters 6-digit OTP on `OtpVerificationScreen` → Supabase Auth issues JWT (`auth.uid()`).
3. **Profile Lookup:** App queries `retailers` where `user_id = auth.uid()`.
   - **No record found:** Route to `/complete-profile` (`RetailerRegistrationScreen`). Retailer submits shop name, owner name, business type, FSSAI (optional/configurable), shop address, city, district, state, pincode, area. Insert into `profiles` + `retailers` (`approval_status = 'WAITING_APPROVAL'`), plus default row in `retailer_addresses`.
   - **`WAITING_APPROVAL`:** Route to `/approval-pending`. Cannot browse/place orders.
   - **`SUSPENDED` / `BLOCKED` / `REJECTED` / `DEACTIVATED`:** Route to `/account-status` (or `/account-on-hold`), displaying `hold_reason`.
   - **`APPROVED`:** Route to `/home`.
4. **Admin Review:** Admin opens `/retailers` or `/retailers/[id]`, verifies documents (`retailer_documents`), and clicks **Approve** (`APPROVED`) or **Reject** (`REJECTED`) with reason. Trigger writes to `audit_logs`, `retailer_timeline_events`, and `notifications`.

---

## 2. Automated Ordering Schedule Gate (Rule 4.1)

1. **No Manual Master Switch:** Admin configures recurring `open_time` / `close_time` per weekday (`ordering_schedules` + `weekly_days` JSONB or child table) and calendar holiday closures (`ordering_schedule_exceptions`).
2. **Evaluation Function (`is_ordering_window_open()`):**
   - Converts `NOW()` to `Asia/Kolkata` (`AT TIME ZONE 'Asia/Kolkata'`).
   - Checks if today's date falls in an active `ordering_schedule_exceptions` row → if yes, `CLOSED` with `closure_reason`.
   - Checks if today's ISO weekday (`1..7`) is enabled and `CURRENT_TIME BETWEEN open_time AND close_time` → `OPEN` or `CLOSED`.
3. **Enforcement:** Both Flutter UI (via Realtime subscription) and `place_retailer_order()` PostgreSQL RPC enforce this gate atomically.

---

## 3. Order Placement & "One Pending-Payment" Block (Rule 4.4)

1. **Pre-check:** Retailer adds items to cart and taps **Place Order** on `CheckoutScreen`.
2. **Atomic DB Transaction (`place_retailer_order`):**
   - Locks retailer row (`SELECT ... FROM retailers WHERE id = v_retailer_id FOR UPDATE`).
   - Verifies `approval_status = 'APPROVED'`.
   - Verifies `is_ordering_window_open() = TRUE`.
   - **Rule 4.4 Check:** Verifies NO existing order for `retailer_id` has `payment_status = 'PENDING'` and `order_status <> 'CANCELLED'`.
   - Reads live `products` (`is_available = TRUE`, `is_active = TRUE`), validates `quantity >= minimum_order_qty`, computes `line_total = quantity * wholesale_price` server-side.
   - Computes `subtotal`, `delivery_charge` (from `business_settings` threshold or flat rate), `total_payable`.
   - Inserts `orders` (`order_status = 'PLACED'`, `payment_status = 'PENDING'`, `delivery_status = 'NOT_ASSIGNED'`), `order_items` (immutable snapshots), `deliveries` (`delivery_status = 'NOT_ASSIGNED'`), `invoices` (`status = 'ISSUED'`), `invoice_items`, `payments` (`status = 'PENDING'`), and `order_status_history`.
   - If `payment_method = 'COD'`, sets `retailers.has_pending_payment_block = TRUE` (or derived dynamically + cached flag updated via trigger).
   - Inserts `notifications` for Admin & Retailer.

---

## 4. Decoupled Independent Status Triad (Rule 4.2)

Every order maintains three independent lifecycles:

1. **Order Lifecycle:**
   `PLACED` → `CONFIRMED` → `PROCESSING` → `READY_FOR_DELIVERY` → `OUT_FOR_DELIVERY` → `DELIVERED`
   *(Terminal alternatives: `CANCELLED`, `DELIVERY_FAILED`)*
2. **Payment Lifecycle:**
   `PENDING` → `PROCESSING` → `PAID`
   *(Edge states: `FAILED`, `PARTIALLY_PAID`, `REFUNDED`, `VOIDED`)*
3. **Delivery Lifecycle:**
   `NOT_ASSIGNED` → `ASSIGNED` → `PICKED_UP` → `OUT_FOR_DELIVERY` → `DELIVERED`
   *(Edge states: `DELIVERY_FAILED`, `RETURNED`)*

---

## 5. Cash on Delivery (COD) & Manual Admin Settlement (Rule 4.3)

1. COD order starts with `payment_status = 'PENDING'`. Retailer is now blocked from placing a second order (Rule 4.4).
2. Delivery can progress to `DELIVERED` while `payment_status` remains `PENDING`.
3. **Admin Settlement (`record_manual_payment` RPC):**
   - Admin opens `/payments` or `/orders`, enters `amount_collected`, `payment_method` (`COD`, `UPI`, `BANK_TRANSFER`), mandatory `receipt_number` (OD-006), and `notes`.
   - DB transaction updates `payments` (`status = 'PAID'`, `recorded_by_admin_id`, `receipt_number`, `verified_at = NOW()`), updates `orders.payment_status = 'PAID'`, updates `invoices` (`amount_paid`, `balance_due = 0`, `status = 'PAID'`).
   - Re-evaluates Rule 4.4: if no other `PENDING` orders exist, sets `retailers.has_pending_payment_block = FALSE`.
   - Appends to `audit_logs`, `order_status_history`, and `notifications`.

---

## 6. Simplified Delivery Dispatch (ADR-013)

1. Admin opens `/deliveries` and selects an unassigned order (`delivery_status = 'NOT_ASSIGNED'`).
2. Admin enters **Driver Name**, **Driver Phone**, and **Common Van Info** (e.g., `"Yog Milk Delivery Van"`). No route or fleet tables are used.
3. DB updates `deliveries` (`driver_name`, `driver_phone`, `common_van_info`, `delivery_status = 'ASSIGNED'`), syncs `orders.delivery_status = 'ASSIGNED'`, and writes `delivery_status_history` + `audit_logs`.
4. Retailer's `DeliveryTrackingScreen` reads `deliveries` and displays **only** `driver_name`, `driver_phone`, and status timeline.

---

## 7. Non-GST Commercial Invoicing (Rule 4.5)

- Every order generates a 1-to-1 `invoices` record (`INV-YYYY-NNNNNN`) titled **"Commercial Invoice / Delivery Memo"**.
- Snapshots YOG MILK firm details + FSSAI (`11524022000189`), retailer details, and itemized lines (`invoice_items`).
- Zero GSTIN, HSN, CGST, SGST, or IGST fields.
- If an order is `CANCELLED`, the invoice transitions to `VOIDED`, and any pending COD payment is voided, releasing Rule 4.4.
