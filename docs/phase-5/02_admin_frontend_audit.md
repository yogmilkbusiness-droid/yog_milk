# YOG MILK — Stage 5A: Admin Web Dashboard Frontend Audit
*Phase 5 Database Architecture — Read-Only Source Code Inspection Report*
*Audit Date: 30 November 2026 | Auditor: Phase 5 Database Architect*

---

## 1. Application Summary

| Property | Value |
|---|---|
| Framework | Next.js 14.2.20 (App Router) |
| Language | TypeScript (strict mode) |
| Styling | Tailwind CSS |
| Icons | Lucide React |
| Charts | Recharts |
| State | In-memory mock repos + localStorage event bus (`store-sync.ts`) |
| Build Check | 17/17 routes compiled — Exit 0 |
| TypeScript | 0 errors (`tsc --noEmit`) |
| Lint | 0 errors (`next lint`) |

---

## 2. Complete Route Map

| Route | Page Purpose | Key Actions |
|---|---|---|
| `/login` | Admin authentication | Username/password mock login |
| `/` (dashboard) | Live operational overview | KPIs, charts, alerts, recent orders |
| `/retailers` | Retailer management | Approve/Reject/Suspend, Add Shop, CSV export |
| `/retailers/[id]` | Retailer 360° profile | 7 tabs: Overview, Orders, Payments, Deliveries, Invoices, Notifications, Timeline |
| `/orders` | Order queue management | Filter, advance status, view detail modal |
| `/payments` | Payment desk | Record COD cash, filter by status |
| `/deliveries` | Delivery dispatch desk | Assign driver, update delivery status |
| `/catalog` | Product catalog management | Add/Edit/Toggle SKUs, manage categories |
| `/schedule` | Ordering window config | Set hours, days, add holiday exceptions |
| `/invoices` | Invoice management | View, download, void invoices |
| `/notifications` | Broadcast center | Send targeted/broadcast notifications |
| `/reports` | Analytics & reporting | Revenue, volume, retailer charts, CSV export |
| `/audit` | Append-only audit trail | Immutable action log per entity |
| `/settings` | Platform settings | Business info, billing footer, FSSAI |
| `/components-showcase` | Dev design tokens page | (Dev-only, hidden from sidebar) |

---

## 3. TypeScript Type Contracts — Complete Reference

### 3.1 Retailer Contract
```typescript
type RetailerApprovalStatus = "APPROVED" | "WAITING_APPROVAL" | "SUSPENDED" | "BLOCKED" | "REJECTED";

interface Retailer {
  id: string;                      // 'ret-001'
  accountCode: string;             // 'YM-CUST-8839'
  businessName: string;
  ownerName: string;
  phone: string;
  email?: string;
  city: string;
  area: string;
  deliveryAddress: string;
  boothNumber?: string;
  status: RetailerApprovalStatus;
  statusNote?: string;
  hasPendingPaymentBlock: boolean;
  outstandingBalance: number;
  totalOrdersCount: number;
  totalBilledValue: number;
  totalPaymentsReceived: number;
  deliveredOrdersCount: number;
  registeredAt: string;            // ISO date
  verifiedAt?: string;
  verifiedBy?: string;
  assignedRouteId: string;         // Legacy route field (ADR-013: simplified delivery)
  assignedRouteName: string;
  deliverySlot: string;            // 'Dawn Slot (05:30 – 07:00 AM)'
  dailyMilkDemandLiters: number;
  fssaiNumber: string;
  gstExemptNotice: string;
  lastOrderCode?: string;
  lastOrderDate?: string;
  lastOrderAmount?: number;
  lastPaymentDate?: string;
  lastPaymentAmount?: number;
  lastPaymentMethod?: string;
  frequentProducts: FrequentProduct[];
  documents: RetailerDocument[];
  timeline: RetailerTimelineEvent[];
}

interface RetailerDocument {
  id: string;
  title: string;
  documentType: "FSSAI_LICENSE" | "SHOP_ESTABLISHMENT" | "IDENTITY_PROOF" | "STOREFRONT_PHOTO";
  fileNumber?: string;
  status: "VERIFIED" | "PENDING_REVIEW" | "REJECTED";
  verifiedAt?: string;
}
```

> **Note:** Admin `Retailer` has `assignedRouteId/assignedRouteName` — these are legacy fields from pre-ADR-013. In the database, only `driver_name + driver_phone + common_van_info` per delivery is needed. Route fields should NOT create a routes table.

### 3.2 Order Contract
```typescript
type OrderStatus = "PLACED" | "CONFIRMED" | "PROCESSING" | "READY_FOR_DELIVERY" | "OUT_FOR_DELIVERY" | "DELIVERED" | "CANCELLED" | "DELIVERY_FAILED";
type PaymentStatus = "PENDING" | "PROCESSING" | "PAID" | "FAILED" | "PARTIALLY_PAID" | "REFUNDED";
type DeliveryStatus = "NOT_ASSIGNED" | "ASSIGNED" | "PICKED_UP" | "OUT_FOR_DELIVERY" | "DELIVERED" | "DELIVERY_FAILED" | "RETURNED";

interface Order {
  id: string;
  orderCode: string;              // 'YM-2026-000142'
  consignmentId?: string;         // 'YMD-2026-000142'
  retailerId: string;
  retailerBusinessName: string;
  retailerOwnerName?: string;
  retailerPhone: string;
  retailerArea: string;
  retailerFssai?: string;
  orderDate: string;
  orderTime?: string;
  dateKey?: string;               // '2026-10-31'
  orderStatus: OrderStatus;
  paymentStatus: PaymentStatus;
  deliveryStatus: DeliveryStatus;
  paymentMethod: "COD" | "ONLINE";
  items: OrderItem[];
  subtotal: number;
  deliveryCharge: number;
  totalPayable: number;
  deliveryAddress: string;
  deliveryRouteId?: string;       // Legacy (ADR-013: not used in DB)
  deliveryRouteName?: string;     // Legacy
  deliveryDriverName?: string;
  deliveryDriverPhone?: string;
  deliveryVehicleNumber?: string;
  crateCount?: number;
  coldBoxTemp?: string;
  scheduledSlot?: string;
  deliveredAt?: string;
  invoiceNumber?: string;
  notes?: string;
  deliveryNotes?: string;
  deliveryFailureReason?: string;
  deliveryFollowUpAction?: string;
  statusHistory?: OrderStatusHistoryItem[];
}

interface OrderItem {
  productId: string;
  productName: string;
  packSize: string;
  quantity: number;
  crateCount: number;
  unitPrice: number;
  lineTotal: number;
  fatPercentage?: number;
  snfPercentage?: number;
  batchCode?: string;
  specs?: string;
}

interface OrderStatusHistoryItem {
  id: string;
  fromStatus?: OrderStatus | DeliveryStatus | PaymentStatus;
  toStatus: OrderStatus | DeliveryStatus | PaymentStatus;
  statusType: "ORDER" | "DELIVERY" | "PAYMENT";
  timestamp: string;
  adminId: string;
  adminName: string;
  reason?: string;
  notes?: string;
}
```

### 3.3 Payment Contract
```typescript
interface PaymentRecord {
  id: string;                    // 'PAY-2026-000142'
  orderId: string;
  orderCode: string;
  consignmentId?: string;
  retailerId: string;
  retailerBusinessName: string;
  retailerOwnerName?: string;
  retailerArea: string;
  retailerPhone?: string;
  amount: number;
  paymentMethod: "COD" | "ONLINE" | "BANK_TRANSFER" | "UPI";
  paymentStatus: PaymentStatus;
  recordedByAdminId?: string;
  recordedByAdminName?: string;
  receiptNumber?: string;        // Physical vault voucher slip
  transactionReference?: string; // Razorpay UPI / Gateway ID
  recordedAt: string;
  dateKey?: string;
  notes?: string;
  overdueDays?: number;
  hasPendingPaymentBlock?: boolean;
}

interface RecordCashPaymentParams {
  orderId: string;
  amountCollected: number;
  paymentMethod: "COD" | "UPI" | "BANK_TRANSFER";
  adminId: string;
  adminName: string;
  receiptNumber?: string;
  notes?: string;
}
```

### 3.4 Delivery Contract (ADR-013 Simplified)
```typescript
interface DeliveryConsignment {
  id: string;                   // 'YMD-2026-000142'
  orderId: string;
  orderCode: string;
  retailerId: string;
  retailerName: string;
  retailerPhone: string;
  deliveryAddress: string;
  area: string;
  driverName: string;           // ADR-013: only field for driver identity
  driverPhone: string;          // ADR-013: only field for driver contact
  commonVanInfo: string;        // 'Yog Milk Delivery Van' (simple label)
  cratesCount: number;
  itemsSummary: string;
  orderTotal: number;
  paymentMethod: "COD" | "ONLINE";
  deliveryStatus: DeliveryStatus;
  scheduledSlot: string;
  estimatedDeliveryTime?: string;
  deliveredAt?: string;
  failureReason?: string;
  followUpAction?: string;
  dispatchNotes?: string;
}
```

### 3.5 Invoice Contract
```typescript
interface Invoice {
  id: string;
  invoiceNumber: string;        // 'INV-2026-0489'
  orderId: string;
  orderCode: string;
  retailerId: string;
  retailerBusinessName: string;
  retailerOwnerName?: string;
  retailerAddress?: string;
  retailerFssai?: string;
  invoiceDate: string;
  billedTotal: number;
  amountPaid: number;
  balanceDue: number;
  status: "ISSUED" | "PAID" | "CANCELLED";
  items: InvoiceItem[];         // Immutable product snapshots
  pdfStoragePath?: string;
}

interface InvoiceItem {
  productName: string;          // Snapshot at time of invoice
  packSize: string;
  quantity: number;
  unitPrice: number;
  lineTotal: number;
}
```

### 3.6 Schedule Contract
```typescript
interface OrderingSchedule {
  id: string;
  recurringOpenTime: string;    // '07:00:00'
  recurringCloseTime: string;   // '17:00:00'
  operatingDays: number[];      // [1,2,3,4,5,6] = Mon–Sat
  businessTimezone: string;     // 'Asia/Kolkata'
  isCurrentlyOpen: boolean;
  nextOpenAt?: string;
  exceptions: ScheduleException[];
}

interface ScheduleException {
  id: string;
  date: string;                 // 'YYYY-MM-DD'
  reason: string;
  closureType: "HOLIDAY" | "MAINTENANCE" | "SPECIAL_EVENT";
}
```

### 3.7 Audit Log Contract
```typescript
interface AuditLogEntry {
  id: string;
  timestamp: string;
  actorId: string;
  actorName: string;
  actorRole: string;
  actionType: string;           // 'RECORD_COD_PAYMENT' | 'APPROVE_RETAILER' | etc.
  targetEntityType: string;     // 'ORDER' | 'RETAILER' | 'PAYMENT' | etc.
  targetEntityId: string;
  description: string;
  beforeState?: Record<string, unknown>;
  afterState?: Record<string, unknown>;
  ipAddress?: string;
}
```

### 3.8 Notification Contract
```typescript
interface AdminNotification {
  id: string;
  title: string;
  body: string;
  targetAudience: "ALL_RETAILERS" | "SPECIFIC_RETAILER" | "ADMIN_ONLY";
  targetRetailerId?: string;
  eventType: string;
  isRead: boolean;
  createdAt: string;
  referenceId?: string;
  referenceType?: string;
}
```

---

## 4. Admin Repository Functions — Complete Reference

### 4.1 Retailer Repository (admin-retailers.ts)
```typescript
getAllRetailers(): Retailer[]
getRetailerById(id: string): Retailer | null
updateRetailerStatus(id, status, adminId, reason?): Retailer
updateRetailerInfo(id, updates, adminId): Retailer
getPendingVerificationRetailers(): Retailer[]
createMockRetailer(data): Retailer                    // Admin "Add Shop" action
subscribeMockStoreUpdate(cb): () => void              // Reactive event bus
```

### 4.2 Order Repository (admin-orders-repo.ts)
```typescript
getAllOrders(filters?): Order[]
getOrderById(id): Order | null
advanceOrderStatus(id, adminId, adminName, reason?): Order   // State machine guard
cancelOrder(id, adminId, adminName, reason): Order
getOrdersByRetailerId(retailerId): Order[]
voidPendingPaymentForCancelledOrder(orderId): void   // Rule 4.4 release
subscribeMockStoreUpdate(cb): () => void
```

### 4.3 Billing / Payment Repository (admin-billing-repo.ts)
```typescript
getAllPayments(): PaymentRecord[]
getPendingPayments(): PaymentRecord[]
getPaymentsByRetailerId(retailerId): PaymentRecord[]
getPaymentByOrderId(orderId): PaymentRecord | null
recordManualCashPayment(params: RecordCashPaymentParams): PaymentRecord
  // → Validates amount, records receipt#, updates order.paymentStatus = PAID
  // → Releases Rule 4.4 retailer ordering block
  // → Creates audit log entry
  // → Updates invoice.status = PAID
subscribeMockStoreUpdate(cb): () => void
```

### 4.4 Catalog Repository (admin-catalog.ts)
```typescript
getAllProducts(): Product[]
getProductById(id): Product | null
createProduct(data): Product            // Duplicate slug guard
updateProduct(id, updates): Product
toggleProductAvailability(id): Product
getCategories(): Category[]
createCategory(data): Category
deleteCategory(id): void                // Blocks if category has products
```

### 4.5 Schedule Repository (admin-schedule-repo.ts)
```typescript
getSchedule(): OrderingSchedule
updateSchedule(updates): OrderingSchedule
addException(exception): ScheduleException
removeException(exceptionId): void
isCurrentlyOpen(): boolean
getNextOpenTime(): string | null
```

### 4.6 Reports Repository (admin-reports-repo.ts)
```typescript
getRevenueByDateRange(start, end): RevenueData[]
getOrderVolumeByDateRange(start, end): VolumeData[]
getTopProducts(limit): TopProductData[]
getTopRetailers(limit): TopRetailerData[]
getPaymentMethodBreakdown(): PaymentBreakdown
getDeliveryMetrics(): DeliveryMetrics
```

### 4.7 Audit Repository (admin-audit-repo.ts)
```typescript
getAuditLogs(filters?): AuditLogEntry[]
addAuditLog(entry: AuditLogEntry): void   // Append-only
getAuditLogsByEntity(entityType, entityId): AuditLogEntry[]
```

### 4.8 Notifications Repository (admin-notifications-repo.ts)
```typescript
getAllNotifications(): AdminNotification[]
getUnreadNotifications(): AdminNotification[]
markNotificationRead(id): void
sendBroadcastNotification(data): AdminNotification
sendTargetedNotification(retailerId, data): AdminNotification
```

---

## 5. Admin Page — Backend Requirements

### Dashboard (`/`)
- **Reads:** Live KPI aggregates (total orders today, pending collections, unassigned deliveries, revenue MTD)
- **Realtime:** `orders`, `payments`, `deliveries` subscription for live counts
- **Computed:** Revenue chart data grouped by day, order status funnel

### Retailers (`/retailers`)
- **Reads:** `getAllRetailers()` with search + status filter
- **Writes:** `updateRetailerStatus()`, `createMockRetailer()`
- **Export:** CSV of all retailers

### Retailer 360° (`/retailers/[id]`)
- **7 Tabs read:**
  1. Overview — retailer profile + summary metrics
  2. Orders — `getOrdersByRetailerId(id)`
  3. Payments — `getPaymentsByRetailerId(id)`
  4. Deliveries — filter deliveries by retailer
  5. Invoices — filter invoices by retailer
  6. Notifications — notifications sent to this retailer
  7. Timeline — `RetailerTimelineEvent[]` from retailer record

### Orders (`/orders`)
- **Reads:** `getAllOrders()` with multi-filter (status, payment, retailer, date)
- **Writes:** `advanceOrderStatus()`, `cancelOrder()`
- **Realtime:** Subscribe for new order arrivals

### Payments (`/payments`)
- **Reads:** `getAllPayments()` / `getPendingPayments()`
- **Writes:** `recordManualCashPayment()` — CRITICAL: releases Rule 4.4 block
- **Export:** CSV of payments

### Deliveries (`/deliveries`)
- **Reads:** `getConsignments()` with filter
- **Writes:** `assignDriver(orderId, driverName, driverPhone, commonVanInfo)`, `updateDeliveryStatus()`

### Catalog (`/catalog`)
- **Reads:** `getAllProducts()`, `getCategories()`
- **Writes:** `createProduct()`, `updateProduct()`, `toggleProductAvailability()`, `createCategory()`, `deleteCategory()`

### Schedule (`/schedule`)
- **Reads:** `getSchedule()`
- **Writes:** `updateSchedule()`, `addException()`, `removeException()`

### Invoices (`/invoices`)
- **Reads:** All invoices with filter
- **Writes:** Download (Supabase Storage presigned URL), Void/Cancel invoice

### Notifications (`/notifications`)
- **Reads:** All notifications
- **Writes:** `sendBroadcastNotification()`, `sendTargetedNotification()`, `markNotificationRead()`

### Reports (`/reports`)
- **Reads:** Aggregated analytics with date-range filter
- **Export:** CSV of revenue/order data

### Audit (`/audit`)
- **Reads:** Append-only `getAuditLogs()` — immutable, never mutated
- **Realtime:** Subscribe for new audit entries

### Settings (`/settings`)
- **Reads/Writes:** Business info (name, FSSAI, address), billing footer text, delivery charge config

---

## 6. Cross-App Data Consistency Analysis

### Field Name Mismatches (Flutter vs Admin)
| Concept | Flutter Field | Admin TypeScript Field | DB Column (Proposed) |
|---|---|---|---|
| Delivery reference | `deliveryReference` | `consignmentId` | `delivery_code` |
| Payment method | `'RAZORPAY_ONLINE'` | `'ONLINE'` | `'ONLINE'` (normalize) |
| Order status | camelCase enum | UPPER_SNAKE_CASE string | UPPER_SNAKE_CASE |
| Retailer status | `waitingApproval` | `'WAITING_APPROVAL'` | `'WAITING_APPROVAL'` |
| Retailer status | `deactivated` | *(missing from admin)* | Add `'DEACTIVATED'` |
| Payment status | `partiallyRefunded` | `'PARTIALLY_PAID'` | Unify as `'PARTIALLY_PAID'` |

### Data Model Gaps in Admin vs Flutter
- Admin `Retailer` has `assignedRouteId/assignedRouteName` — these are legacy; DB should NOT create a `routes` table per ADR-013
- Admin `Order` has `deliveryVehicleNumber` — this is legacy; DB should only have `common_van_info`
- Flutter `AddressEntity` supports multiple addresses per retailer — DB needs `retailer_addresses` table (not just delivery_address in `retailers`)

---

## 7. Identified Business Rules in Admin Code

1. **Order state machine:** `advanceOrderStatus()` has guard — only valid forward transitions are allowed (no skipping states)
2. **Payment recording (Rule 4.3):** `recordManualCashPayment()` requires `receiptNumber` (OD-006 resolution), validates amount, updates `paymentStatus` → `PAID`, releases Rule 4.4 block
3. **Rule 4.4 release:** Triggered by `recordManualCashPayment()` and `voidPendingPaymentForCancelledOrder()`
4. **Category deletion guard:** `deleteCategory()` blocks if products exist under that category
5. **Product slug uniqueness:** `createProduct()` enforces unique slug
6. **Audit log immutability:** `addAuditLog()` is append-only — no delete, no update methods exist
7. **Retailer 360° boundary:** Tab data scoped strictly to `retailerId` parameter (security isolation pattern)
