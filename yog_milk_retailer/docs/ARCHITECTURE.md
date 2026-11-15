# System Architecture — Yog Milk Retailer Application

## 1. Architectural Philosophy & Layered Topology
The Yog Milk Retailer Application is engineered according to **Clean Feature-First Architecture** with strict separation of concerns across five distinct tiers:

```
┌────────────────────────────────────────────────────────┐
│                   PRESENTATION TIER                    │
│   (Screens, Dialogs, Bottom Sheets, Design System)     │
└───────────────────────────┬────────────────────────────┘
                            │
┌───────────────────────────▼────────────────────────────┐
│                STATE MANAGEMENT TIER                   │
│   (Riverpod StateNotifiers, AsyncNotifiers, Providers) │
└───────────────────────────┬────────────────────────────┘
                            │
┌───────────────────────────▼────────────────────────────┐
│                  BUSINESS LOGIC TIER                   │
│   (Rule 4.1 Gate, Rule 4.4 Debt, Non-GST Tax Rules)    │
└───────────────────────────┬────────────────────────────┘
                            │
┌───────────────────────────▼────────────────────────────┐
│                    REPOSITORY TIER                     │
│   (Abstract Interfaces, DTOs, Mappers, Serializers)    │
└───────────────────────────┬────────────────────────────┘
                            │
┌───────────────────────────▼────────────────────────────┐
│              DATA & CLOUD INFRASTRUCTURE               │
│   (Supabase Auth, PostgreSQL 15, Storage, Razorpay)    │
└────────────────────────────────────────────────────────┘
```

---

## 2. Decoupled State Machines: The "Status Triad"
A core architectural principle of Yog Milk is the decoupling of order progression from financial settlement and physical dispatch. A composite state (such as `PROCESSING_AND_UNPAID`) causes exponential state explosions. Instead, three independent state machines govern each order:

```
1. ORDER STATUS (Production / Fulfillment Progression):
   [PLACED] ──► [CONFIRMED] ──► [PROCESSING] ──► [READY_FOR_DELIVERY] ──► [DELIVERED]
       │             │              │
       └─────────────┴──────────────┴──────────► [CANCELLED]

2. PAYMENT STATUS (Financial Settlement):
   [PENDING] ──► [PROCESSING] ──► [PAID]
       │                            │
       └──► [FAILED]                └──► [REFUNDED]

3. DELIVERY STATUS (Physical Logistics):
   [NOT_ASSIGNED] ──► [ASSIGNED] ──► [PICKED_UP] ──► [OUT_FOR_DELIVERY] ──► [DELIVERED]
                                                            │
                                                            └──► [DELIVERY_FAILED]
```

---

## 3. Core Business Rule Engines

### 3.1 Rule 4.1: Operational Ordering Window Gate
- **Purpose**: Controls when retailers can submit daily dawn orders.
- **Hours**: Configurable by admin (e.g., 07:00 to 17:00 IST daily).
- **Behavior When CLOSED**:
  - Retailers can browse products, view details, search, review past orders, and view invoices.
  - Adding to cart is allowed, but order submission (`CheckoutScreen` button and `Buy Now`) is hard-blocked.
  - Rejection message: *"The ordering window is closed. We'll notify you when ordering opens again."*
  - **Backend Enforcement**: When connected to Supabase, a PostgreSQL trigger / Edge Function validates server timestamp (`Asia/Kolkata`) before committing any order record.

### 3.2 Rule 4.4: Pending Payment Debt Block
- **Purpose**: Protects the dairy from runaway uncollected COD debt.
- **Rule**: If a retailer has an existing order with `Payment Status = PENDING` (e.g. delivered COD order awaiting cash collection), they are blocked from placing subsequent orders.
- **Behavior**:
  - Alert banner displayed prominently on Home, Cart, and Checkout.
  - Quick link provided to inspect the blocking order and initiate payment.
  - Once settled (admin confirms COD or online payment verified), ordering rights are restored immediately.

### 3.3 Rule 4.5: Non-GST Commercial Farm Billing
- **Purpose**: Pure agricultural dairy compliance.
- **Rule**: Strictly non-GST commercial invoicing.
- **Format**: "Commercial Farm Memo / Bill of Supply".
- **Zero Tax Speculation**: No GSTIN, CGST, SGST, IGST, or HSN codes are rendered.

### 3.4 Packaging & Crate Increment Rules
- **Minimum Order Quantity**: Minimum 1 crate per dairy SKU.
- **Crate Increments**: Quantities must increment in whole crates (e.g., 12 or 24 packets per crate).

---

## 4. Security & Data Integrity Architecture

### 4.1 Database Tenancy & Row Level Security (RLS)
- In the Supabase PostgreSQL backend, every table references `retailer_id` linked to `auth.users.id`.
- RLS Policies enforce:
  ```sql
  -- Retailers can only read their own orders
  CREATE POLICY "Retailers read own orders"
  ON public.orders FOR SELECT
  USING (auth.uid() = (SELECT profile_id FROM public.retailers WHERE id = orders.retailer_id));
  ```
- Admin operations (status transitions, COD payment marking, schedule adjustments) are restricted to authorized roles via RBAC (`user_roles`).

### 4.2 Commercial Snapshotting
- Prices fluctuate seasonally in the dairy industry.
- When an order is committed, `order_items` stores:
  - `product_name_snapshot`
  - `pack_size_snapshot`
  - `unit_price_snapshot`
  - `line_total`
- Changing product catalog prices tomorrow will NEVER alter past order totals or historical invoices.

### 4.3 Payment Verification Idempotency
- Online payments through Razorpay must be verified server-side using cryptographic signature verification.
- Webhook payloads are hashed and recorded in `payment_webhook_events` to prevent duplicate crediting.
