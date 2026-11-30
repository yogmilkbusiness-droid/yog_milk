# Client Requirements — Yog Milk Retailer Application

## 1. Scope & Objective
This document details every mandatory functional, operational, business, and legal requirement for the Yog Milk Retailer Android application, matching Client Specifications (Sections 3.1 to 3.10).

---

## 2. Requirement Specifications

### 2.1 Authentication & Retailer Onboarding (Section 3.1)
- **Phone Number + OTP Authentication**: Authenticate retailers via Indian mobile number (+91) and 6-digit OTP (Phase 4 `MockAuthRepository`; planned Supabase Phone Auth + MSG91 Send SMS Hook).
- **Retailer Registration**: Collect shop/business name, owner name, verified contact number, optional email, business type, business address, landmark, area pincode, and delivery drop point.
- **Account Statuses**:
  - `Pending Approval`: New retailer account awaiting admin review.
  - `Active`: Verified and approved by admin; authorized to place orders.
  - `Rejected`: Registration declined by operations.
  - `Deactivated`: Temporarily disabled.
  - `Suspended` / `On Hold`: Blocked due to operational or financial issues.
- **Strict Business Rules**:
  - Phone OTP authentication alone does not grant ordering rights.
  - New registrations MUST default to `Pending Approval`.
  - Only `Active` retailers can submit orders.
  - Explanatory UI must be displayed for unapproved, inactive, or suspended accounts.
  - Admin approval management via administrative portal.

### 2.2 Home Dashboard (Section 3.2)
- **Retailer Profile Display**: Personalized greeting (`Namaste, <Owner Name> 🙏`), shop name, and delivery location.
- **Operational Schedule Gate**:
  - Real-time indicator for ordering window (`OPEN` / `CLOSED`).
  - Displays daily opening and closing time (e.g., 07:00 to 17:00 IST).
  - Next opening countdown when closed.
- **Quick Actions & Discovery**:
  - "Order Usual / Reorder Last Basket" with 1-tap reorder CTA.
  - Product categories carousel / filter pills.
  - Frequently purchased products with quick-add crate actions.
- **Status & Alerts**:
  - Current active order status and delivery progression.
  - Pending payment debt restriction notice (when COD or invoice debt is outstanding).
  - Recent Non-GST commercial invoices list.
  - Operational notification announcements and daily plant dispatch notices.

### 2.3 Product Catalogue & Pricing (Section 3.3)
- **Product Taxonomy**: Hierarchical categories (Cow Milk, Buffalo Milk, Ghee, Curd/Dahi, Buttermilk/Taak, Paneer).
- **Search & Filtering**: Live text search across product name, description, and pack size; fat content filter (`low` / `high`).
- **Product Attributes**: High-res images/icons, product name, pack size (500ml, 1L, 1kg), unit, current wholesale price, Fat/SNF standardized purity badges, and availability status.
- **Packaging & Crate Rules**:
  - All milk is packaged and distributed in crates (e.g. 1 crate = 12 or 24 packets).
  - Enforce minimum order quantity (minimum 1 crate).
  - Enforce quantity increments (must be whole crate multiples).
- **Pricing Integrity**:
  - Backend must calculate all prices from trusted current product records.
  - Frontend-submitted prices must NEVER be trusted.
  - Historical order price snapshots must remain strictly immutable.
  - Support wholesale/retailer-tier pricing.

### 2.4 Cart & Checkout (Section 3.4)
- **Cart Capabilities**: Multiple products in one order, crate quantity selector, individual line totals, subtotal, approved delivery charge rules (e.g. ₹50 under ₹3000, free >= ₹3000), and final payable amount.
- **Backend Order Validation Checks**:
  1. Retailer account status must be `Active`.
  2. Current timestamp must be within the active `Ordering Window`.
  3. All items must have live product availability (`is_available = true`).
  4. Minimum order quantities and crate increments must be satisfied.
  5. Current pricing must be evaluated server-side.
  6. Unpaid order debt block must be clear (Rule 4.4).
- **Ordering Window Rule**:
  - When closed, retailers can browse and review past orders, but cannot place new orders or use "Buy Now".
  - Existing carts cannot bypass the closed window.
  - Rejection message: *"The ordering window is closed. We'll notify you when ordering opens again."*
  - Rejection must not create any order record in the database.

### 2.5 Quick Add & Reorder (Section 3.5)
- **Quick Add**: Frequently purchased staples accessible in 1 tap, with immediate crate steppers and instant cart update.
- **Reorder Last Order**:
  - Clones products from previous order into a fresh cart.
  - Re-evaluates current live wholesale pricing and active stock availability.
  - Never mutates historical order records.

### 2.6 Order Management (Section 3.6)
- **Order Progression Lifecycle**: `Processing` → `Ready` → `Out for Delivery` → `Delivered` (with `Cancelled` and `Delivery Failed` exception states).
- **Decoupled Status Triad**:
  - `Order Status` (operational progression)
  - `Payment Status` (`PENDING`, `PAID`, `FAILED`, `REFUNDED`)
  - `Delivery Status` (`NOT_ASSIGNED`, `ASSIGNED`, `OUT_FOR_DELIVERY`, `DELIVERED`, `DELIVERY_FAILED`)
- **Order Details Display**: Unique human-readable order code (format: `YM-YYYY-NNNNNN`), timestamps, item lines with historical price snapshot, delivery address snapshot, Non-GST invoice link, and chronological status history audit timeline.

### 2.7 Payment Management (Section 3.7)
- **Supported Payment Methods**:
  1. Cash on Delivery (COD) — Order created with `Payment Status = PENDING`. Only admin verification marks it `PAID`.
  2. Razorpay Online Payment — Verified server-side via trusted webhook/verification. Never mark `PAID` from frontend callbacks alone.
- **Payment Ledger & History**: Displays amount due, method, transaction/reference ID, timestamp, status, and failed attempts.
- **Unpaid Order Restriction (Rule 4.4)**: A retailer with an existing unpaid COD balance or overdue bill is blocked from placing subsequent orders until settled.

### 2.8 Delivery Management (Section 3.8)
- **Initial Release Scope**: Admin-managed delivery updates, latest status, delivery code/reference (`DEL-YYYY-XXXXX`), **driver name & driver phone number only** (no route or extra van fleet details shown to retailer), and customer delivery notes. Admin assigns driver name, driver phone number, and common van info without route overhead.
- **Explicit Exclusions**: NO live GPS tracking and NO driver mobile app in this phase.

### 2.9 Invoice & Billing (Section 3.9)
- **Invoice Capabilities**: Invoice repository, access from order details, PDF viewing, downloading, and sharing.
- **Mandatory Contents**: Unique invoice number (`INV-YYYY-XXXX`), invoice date, Yog Milk business details, retailer details, order code, product lines, quantities, unit prices, total, payment status, amount paid, and balance due.
- **NON-GST COMMERCIAL INVOICE REQUIREMENT**:
  - MUST NOT display GSTIN, CGST, SGST, IGST, tax rates, or GST tax invoice labels.
  - Formatted strictly as a Commercial Farm Memo / Bill of Supply.

### 2.10 Retailer History & Analytics (Section 3.10)
- **Analytics Metrics**: Lifetime order volume, monthly spend totals, monthly order count, product-wise breakdown, top purchased staples, settlement health, and delivery success rate.
- **Rule**: All calculations must derive from authoritative backend records, never hardcoded dummy values.
