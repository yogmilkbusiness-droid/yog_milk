# YOG MILK — Stage 5B: Missing, Unused & Mismatched Components Audit
*Phase 5 Pre-Database Gap Analysis*
*Date: 30 November 2026*

---

## 1. Legacy / Unused Elements (Do NOT Migrate to Database)

| Item | Location | Reason to Exclude | Governance Reference |
|---|---|---|---|
| `assignedRouteId`, `assignedRouteName` | `yog_milk_admin/lib/contracts/retailer.ts`, `order.ts` | Legacy route-based delivery fields superseded by simplified driver+phone+van model. No `routes` table will be created. | ADR-013 |
| `deliveryVehicleNumber`, `coldBoxTemp` | `yog_milk_admin/lib/contracts/order.ts` | Optional fleet/telemetry fields superseded by `common_van_info` string. | ADR-013 |
| Credit / Wallet / 7-Day Terms | Historical `ARCHITECTURE_PLANNING_PROPOSAL.txt` | Permanently removed from scope. Zero credit tables/columns permitted. | ADR-002 |
| GSTIN / HSN / CGST / SGST / IGST | None in Phase 4 code (mentioned in external prompts) | YOG MILK is non-GST exempt. Zero tax columns permitted. | ADR-010, Rule 4.5 |
| Google Sign-In for Retailers | Replaced in Phase 4 | Retailers authenticate strictly via Phone + OTP (Supabase Auth + MSG91). | ADR-012 |
| `/components-showcase` & `/foundation-preview` | Admin & Flutter dev routes | UI design-token preview pages; require zero database tables. | — |

---

## 2. Schema Mismatches Between Flutter & Admin (Resolved in DB Design)

| # | Area | Flutter Code | Admin Code | Database Standardization |
|---|---|---|---|---|
| 1 | **Retailer Status Enum** | `approved`, `waitingApproval`, `blocked`, `onHold`, `rejected`, `suspended`, `deactivated` | `APPROVED`, `WAITING_APPROVAL`, `SUSPENDED`, `BLOCKED`, `REJECTED` | DB Enum `retailer_status`: `WAITING_APPROVAL`, `APPROVED`, `SUSPENDED`, `BLOCKED`, `REJECTED`, `DEACTIVATED` (map `onHold` → `SUSPENDED`). |
| 2 | **Payment Method Value** | `'COD'`, `'RAZORPAY_ONLINE'` | `'COD'`, `'ONLINE'`, `'UPI'`, `'BANK_TRANSFER'` | DB Enum `payment_method`: `COD`, `ONLINE`, `UPI`, `BANK_TRANSFER`. Flutter maps `RAZORPAY_ONLINE` ↔ `ONLINE`. |
| 3 | **Payment Status Value** | `partiallyRefunded` | `PARTIALLY_PAID` | DB Enum `payment_status`: `PENDING`, `PROCESSING`, `PAID`, `FAILED`, `PARTIALLY_PAID`, `REFUNDED`, `VOIDED`. |
| 4 | **Delivery Reference** | `deliveryReference` (`YMD-2026-8841`) | `consignmentId` (`YMD-2026-000142`) | DB Table `deliveries.delivery_code` (`YMD-YYYY-NNNNNN` or `DEL-YYYY-NNNNNN`). |
| 5 | **Multiple Addresses** | `DeliveryAddressEntity` list in `AddressManagementScreen` | Single `deliveryAddress` string on `Retailer` | Dedicated `retailer_addresses` table + snapshot `delivery_address_snapshot` on `orders`. |
| 6 | **Product Price Alias** | `wholesalePrice` | `price` + `wholesalePrice` | Single authoritative column `wholesale_price NUMERIC(10,2)` on `products`. |
| 7 | **Invoice Status** | Derived from `PaymentLifecycleStatus` (`paid`/`pending`) | `ISSUED`, `PAID`, `VOIDED` | DB Enum `invoice_status`: `ISSUED`, `PAID`, `VOIDED`. |
| 8 | **Order Status History** | `title`, `description`, `isCompleted` | `fromStatus`, `toStatus`, `statusType`, `adminId`, `adminName`, `notes` | Unified `order_status_history` table storing `status_type` (`ORDER`/`PAYMENT`/`DELIVERY`), `from_status`, `to_status`, `actor_id`, `actor_name`, `title`, `description`, `notes`. |

---

## 3. Missing Backend-Only Capabilities (Required in Stage 5D)

1. **Server-Side Order Total Calculation & Price Verification:** Phase 4 calculates totals in Flutter/mock repo. In Phase 5, a PostgreSQL RPC (`place_retailer_order`) MUST read authoritative `wholesale_price` from `products`, compute `subtotal`, `delivery_charge`, and `total_payable` inside an ACID transaction, and reject tampered client prices.
2. **Server-Side Schedule Gate Enforcement:** `place_retailer_order` RPC MUST evaluate `ordering_schedules` + `ordering_schedule_exceptions` in `Asia/Kolkata` timezone before inserting an order.
3. **Server-Side Rule 4.4 Enforcement:** `place_retailer_order` RPC MUST check `EXISTS (SELECT 1 FROM orders WHERE retailer_id = ... AND payment_status = 'PENDING' AND order_status <> 'CANCELLED')` with row-level locking (`FOR UPDATE` on the retailer row) to prevent race-condition double orders.
4. **Razorpay Webhook Idempotency Table:** `payment_webhook_events` table to prevent duplicate processing of `payment.captured` webhooks.
5. **Sequential Human-Readable Code Generators:** PostgreSQL sequences/functions for `YM-YYYY-NNNNNN` (orders), `YMD-YYYY-NNNNNN` (deliveries), `INV-YYYY-NNNNNN` (invoices), `PAY-YYYY-NNNNNN` (payments), and `YM-ACC-NNNN` (retailer account codes).
6. **Automatic Non-GST Invoice Generation:** Trigger/function creating an `invoices` + `invoice_items` snapshot upon order creation, and syncing `amount_received`/`status` when payment settles.
7. **Automated `updated_at` & Append-Only `audit_logs` Protection:** Triggers preventing `UPDATE` or `DELETE` on `audit_logs` and `order_status_history`.
