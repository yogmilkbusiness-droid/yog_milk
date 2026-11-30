# Testing Checklist — Yog Milk Retailer Application

## 1. Quality Standards & Automation Strategy
- **Static Analysis**: Zero errors, zero warnings with strict `flutter_lints` rules under `flutter analyze`.
- **Test Automation**: Comprehensive coverage across unit, widget, and integration tests using `flutter_test`.
- **Target Device**: Physical OPPO CPH2487 (`9ce8b5c9`), Android 16 (API 36).

---

## 2. Feature & Functional Verification Matrix

### 2.1 Authentication & Retailer Profiles
- [x] Splash screen initializes session and navigates to correct route.
- [x] Onboarding carousel renders 3 slides with smooth pagination.
- [x] Welcome screen renders Phone Number Login (+91 default), validation, Continue button, and zero Google Sign-In UI.
- [x] OTP Verification screen renders 6-digit OTP boxes, masked phone number, resend countdown, change number, and mock OTP error/expired states.
- [x] Multi-step Retailer Registration locks verified phone number and submits into `PENDING_APPROVAL`.
- [x] Account Status & Approval screens handle `ACTIVE`, `PENDING_APPROVAL`, `SUSPENDED`, `REJECTED`, and `DEACTIVATED`.
- [x] Phone number validator rejects inputs under 10 digits.
- [x] Unapproved accounts are held at `ApprovalPendingScreen` with support contact options.
- [x] Suspended / On-hold accounts render `AccountOnHoldScreen` with explanation.
- [x] Retailer business registration captures business name, owner name, category, and address.
- [x] Language switcher updates UI instantly across English, Hindi, and Marathi without app restart.

### 2.2 Home Dashboard & Operational Schedule
- [x] Personalized greeting displays owner name and verified shop name.
- [x] Operational gate banner displays real-time `OPEN` / `CLOSED` state and countdown.
- [x] Pending payment alert card appears when debt restriction is active.
- [x] Order Usual card renders item summary, crate count, and 1-tap reorder button.
- [x] Product category chips filter catalog and navigate cleanly.
- [x] Quick Add section renders top products with direct crate steppers.
- [x] Recent Non-GST invoices section renders bill number and total amount.

### 2.3 Product Catalogue, Search & Pricing
- [x] Product catalog renders all dairy SKUs with categories.
- [x] Live search filters products by name, description, and pack size in real time.
- [x] Search empty state renders when no products match with "Reset Filters" action.
- [x] Fat content filter toggles correctly (`low` vs `high` fat).
- [x] Product detail screen displays crate specifications, fat/SNF badges, and purity guarantee.
- [x] Crate quantity stepper increments only in full crate units (12 or 24 pkts).
- [x] Floating cart bar displays total units, total crates, and live subtotal.
- [x] Floating cart bar does not obscure the bottom-most product in the catalog list.

### 2.4 Cart & Checkout Validation Gates
- [x] Cart calculates individual line totals, subtotal, and total crates.
- [x] Free delivery threshold applied when subtotal >= ₹3000 (otherwise ₹50 delivery fee).
- [x] Rule 4.1 Schedule Gate blocks order checkout when ordering window is closed.
- [x] Rule 4.4 Debt Block blocks checkout when active unpaid COD order exists.
- [x] Checkout screen displays Non-GST Commercial Farm Bill breakdown.
- [x] Cash on Delivery (COD) creates order with `Payment Status = PENDING`.
- [x] Order placement generates a unique order code formatted as `YM-YYYY-NNNNNN`.
- [x] Order success screen displays confirmation, morning delivery date, and order summary.

### 2.5 Quick Add & Historical Reordering
- [x] Quick add bottom sheet displays frequently ordered staples with live cart sync.
- [x] Reorder review sheet loads past order items and verifies current availability.
- [x] Tapping anywhere on an in-stock item card toggles selection.
- [x] Reordering clones available items into a fresh cart without altering historical order records.

### 2.6 Order Management & Logistics
- [x] Orders list screen renders filter tabs (`All`, `Active`, `Delivered`, `Cancelled`).
- [x] Order detail screen renders decoupled Status Triad (Order, Payment, Delivery).
- [x] Chronological timeline history displays order milestone timestamps.
- [x] Delivery tracking screen displays delivery reference `DEL-YYYY-XXXXX`, driver phone, and vehicle number.
- [x] Direct link to Non-GST invoice preview from order details.

### 2.7 Invoices & Billing (Non-GST Compliance)
- [x] Invoices list displays all historical commercial bills.
- [x] Invoice detail renders strict Non-GST Commercial Farm Bill layout.
- [x] Zero GST tax labels, GSTIN, CGST, SGST, or IGST rendered.
- [x] PDF bill preview and mock download action functional.

### 2.8 Purchases Analytics & Account Management
- [x] Purchases screen renders monthly spend chart, total volume in Liters, and top staples.
- [x] Settlement health indicators display COD collection status.
- [x] Address management allows adding, updating, and selecting default delivery points.
- [x] Business info screen displays registered FSSAI and shop details.
- [x] Sign Out safely clears active retailer session and redirects to Welcome screen.

---

## 3. Automated Test Suite Execution Summary
- **Total Tests**: 64
- **Passed**: 64
- **Failed**: 0
- **Execution Command**: `flutter test`
- **Static Analysis Command**: `flutter analyze` (0 issues found)
