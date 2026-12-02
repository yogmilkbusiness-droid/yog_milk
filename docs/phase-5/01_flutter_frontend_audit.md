# YOG MILK — Stage 5A: Flutter Retailer App Frontend Audit
*Phase 5 Database Architecture — Read-Only Source Code Inspection Report*
*Audit Date: 30 November 2026 | Auditor: Phase 5 Database Architect*

---

## 1. Application Summary

| Property | Value |
|---|---|
| Framework | Flutter 3.41.2 / Dart |
| State Management | Riverpod 2.6 |
| Navigation | GoRouter 17.5 |
| Localization | Flutter Gen L10n — EN / HI / MR |
| Persistence | SharedPreferences via `MockStorageService` |
| Architecture | Clean Architecture — Feature-first modular |
| Test Coverage | 90/90 tests passing |
| Static Analysis | 0 issues (`flutter analyze`) |

---

## 2. Complete Route Map (app_router.dart)

| Route Path | Screen Class | Auth Guard | Description |
|---|---|---|---|
| `/` | `SplashScreen` | Public | Animated app start, redirects by auth state |
| `/onboarding` | `OnboardingScreen` | Public | App feature walkthrough |
| `/welcome` | `WelcomeScreen` | Public | Phone number entry screen |
| `/otp-verification` | `OtpVerificationScreen` | Public | 6-digit OTP entry |
| `/complete-profile` | `RetailerRegistrationScreen` | Public | Business profile registration |
| `/approval-pending` | `ApprovalPendingScreen` | Public | Shows awaiting admin review state |
| `/account-status` | `AccountStatusScreen` | Public | Shows suspended/rejected/deactivated reason |
| `/account-on-hold` | `AccountOnHoldScreen` | Public | Shows hold details + support |
| `/home` | `HomeScreen` | APPROVED only | Main dashboard |
| `/catalog` | `CatalogScreen` | APPROVED only | Product catalog (`?category=` query param) |
| `/catalog/:productId` | `ProductDetailScreen` | APPROVED only | SKU detail + quick add |
| `/cart` | `CartScreen` | APPROVED only | Cart review + order total |
| `/checkout` | `CheckoutScreen` | APPROVED only | Delivery + payment method selection |
| `/checkout/verifying` | `VerifyingPaymentScreen` | APPROVED only | Razorpay gateway waiting state (`extra: Map`) |
| `/checkout/failed` | `PaymentFailedScreen` | APPROVED only | Failed payment recovery |
| `/orders` | `OrdersListScreen` | APPROVED only | Orders history list |
| `/orders/:orderId` | `OrderDetailScreen` | APPROVED only | Full order detail with timelines |
| `/orders/:orderId/success` | `OrderSuccessScreen` | APPROVED only | Confirmation screen post-order |
| `/orders/:orderId/tracking` | `DeliveryTrackingScreen` | APPROVED only | Live delivery status + driver info |
| `/payments` | `PaymentHistoryScreen` | APPROVED only | Payment history list |
| `/invoices` | `InvoicesListScreen` | APPROVED only | Commercial invoice list |
| `/invoices/:invoiceId` | `InvoiceDetailScreen` | APPROVED only | Invoice detail view |
| `/invoices/:invoiceId/preview` | `InvoicePreviewScreen` | APPROVED only | Print/share preview of invoice |
| `/notifications` | `NotificationsScreen` | APPROVED only | Notification inbox |
| `/account` | `AccountScreen` | APPROVED only | Profile, settings, language |
| `/purchases` | `PurchasesScreen` | APPROVED only | Purchase analytics dashboard |
| `/account/addresses` | `AddressManagementScreen` | APPROVED only | Delivery address CRUD |
| `/account/business` | `BusinessInfoScreen` | APPROVED only | Shop info (read-only) |
| `/components-showcase` | `FoundationPreviewScreen` | Public (Dev) | Design system showcase |

---

## 3. Data Models — Field-Level Specification

### 3.1 RetailerProfileEntity (Dart)
```dart
class RetailerProfileEntity {
  final String id;                        // 'ret-001'
  final String? accountCode;             // 'YM-ACC-0841'
  final String businessName;             // 'Om Sai Dairy & Sweets'
  final String ownerName;               // 'Ramesh Patil'
  final String phone;                   // '+91 98220 12345'
  final String? email;                  // 'ramesh.patil@omsaidairy.in'
  final String? businessType;           // 'Dairy Parlor & Sweet Mart'
  final String? fssaiNumber;            // '21522026000412'
  final String? shopAddress;            // 'Shop No. 4, Anand Nagar, Paud Road'
  final String city;                    // 'Pune'
  final String? district;              // 'Pune'
  final String? state;                 // 'Maharashtra'
  final String? pincode;               // '411038'
  final String area;                   // 'Kothrud'
  final String deliveryAddress;        // Full formatted address
  final RetailerApprovalStatus approvalStatus;
  final bool hasPendingPaymentBlock;   // true if pending COD order
  final String? holdReason;            // Suspension/rejection reason text
}
```

**RetailerApprovalStatus enum:**
- `approved` → DB: `APPROVED`
- `waitingApproval` → DB: `WAITING_APPROVAL`
- `blocked` → DB: `BLOCKED`
- `onHold` → DB: `SUSPENDED`
- `rejected` → DB: `REJECTED`
- `suspended` → DB: `SUSPENDED`
- `deactivated` → DB: `DEACTIVATED`

### 3.2 ProductEntity (Dart)
```dart
class ProductEntity {
  final String id;               // 'prod-001'
  final String name;            // 'Gir Cow Full Cream Milk'
  final String categoryId;      // 'cat-cow'
  final String categoryName;    // 'Cow Milk'
  final String packSize;        // '1L Pouch'
  final int unitsPerCrate;      // 12
  final double wholesalePrice;  // 68.00 (NUMERIC 10,2)
  final double fatPercentage;   // 4.5
  final double snfPercentage;   // 8.5
  final String description;     // Description text
  final bool isAvailable;       // true/false
}
```

### 3.3 OrderEntity (Dart) — Full Model
```dart
class OrderEntity {
  final String id;                           // 'ord-8841'
  final String orderCode;                    // 'YM-2026-8841'
  final DateTime orderDate;
  final OrderLifecycleStatus orderStatus;
  final PaymentLifecycleStatus paymentStatus;
  final DeliveryLifecycleStatus deliveryStatus;
  final String paymentMethod;               // 'COD' | 'RAZORPAY_ONLINE'
  final List<OrderItemEntity> items;
  final double subtotal;                    // 2392.00
  final double deliveryCharge;             // 58.00
  final double totalPayable;               // 2450.00
  final String deliveryAddress;
  final String deliveryReference;          // 'YMD-2026-8841'
  final String? driverName;               // 'Santosh Jadhav'
  final String? driverPhone;              // '+91 98230 11223'
  final String? specialInstructions;
  final String? invoiceNumber;            // 'INV-2026-1049'
  final List<OrderStatusHistoryEntry> statusHistory;
  final List<DeliveryStatusHistoryEntry> deliveryHistory;
}
```

**Status Enums:**
- `OrderLifecycleStatus`: placed, confirmed, processing, readyForDelivery, outForDelivery, delivered, cancelled, deliveryFailed
- `PaymentLifecycleStatus`: pending, processing, paid, failed, refunded, partiallyRefunded
- `DeliveryLifecycleStatus`: notAssigned, assigned, pickedUp, outForDelivery, delivered, failed

### 3.4 OrderItemEntity (Dart)
```dart
class OrderItemEntity {
  final String productId;    // 'prod-001'
  final String productName;  // 'Gir Cow Full Cream Milk 1L' (snapshot)
  final String packSize;     // '1L Pouch' (snapshot)
  final int quantity;        // 24 (total units/pouches)
  final int crateCount;      // 2 (crates)
  final double unitPrice;    // 68.00 (snapshot at order time)
  final double lineTotal;    // 1632.00 (computed: quantity × unitPrice)
}
```

### 3.5 DeliveryAddressEntity (Dart)
```dart
// From address_repository.dart — multi-address support
class DeliveryAddressEntity {
  final String id;
  final String title;            // e.g. 'Main Shop (Dawn Drop Point)'
  final String businessName;     // e.g. 'Om Sai Dairy & Sweets'
  final String street;
  final String area;
  final String city;
  final String pincode;
  final String dropInstructions;
  final bool isDefault;
  final String contactPerson;
  final String contactPhone;
}
```

### 3.6 CommercialInvoiceEntity (Dart)
```dart
// From invoice_repository.dart — Non-GST Commercial Farm Bill
class CommercialInvoiceEntity {
  final String id;
  final String invoiceNumber;    // 'INV-2026-1049'
  final String orderCode;
  final String deliveryReference;
  final DateTime invoiceDate;
  final String supplierBusinessName;
  final String supplierTagline;
  final String supplierAddress;
  final String supplierFssaiNumber;
  final String supplierEmail;
  final String supplierPhone;
  final String retailerBusinessName;
  final String retailerOwnerName;
  final String retailerAddress;
  final String retailerPhone;
  final List<InvoiceLineItemEntity> items;
  final double subtotal;
  final double deliveryFee;
  final double discountAmount;
  final double totalAmount;
  final String paymentMethod;
  final PaymentLifecycleStatus paymentStatus;
  final String? paymentReference;
  final double amountReceived;
}
```

### 3.7 NotificationEntity (Dart)
```dart
// From notification_repository.dart
class NotificationEntity {
  final String id;
  final String title;
  final String body;
  final DateTime timestamp;
  final NotificationCategory category; // all | ordersAndDelivery | billing | updates
  final bool isRead;
  final String? relatedOrderCode;
  final String? relatedInvoiceNumber;
  final String? actionRoute;
  final String? actionLabel;
}
```

### 3.8 OrderingSchedule (Dart — from schedule_repository.dart)
```dart
class OrderingSchedule {
  final bool isWindowOpen;
  final String opensAt;          // e.g. '07:00'
  final String closesAt;         // e.g. '17:00'
  final String nextOpenDisplay;  // e.g. 'Tomorrow at 07:00 AM'
  final String closesAtDisplay;  // e.g. '05:00 PM'
  final List<String> operationalDays;
}
```

---

## 4. Repository Contracts — All Methods

### 4.1 AuthRepository
```dart
abstract class AuthRepository {
  Future<void> sendOtp(String phoneNumber);
  Future<bool> verifyOtp(String phoneNumber, String otp);
  Future<void> signOut();
  Stream<AuthState> watchAuthState();
  RetailerProfileEntity? get currentProfile;
  Future<void> completeRegistration(RegistrationData data);
}
```

### 4.2 OrderRepository
```dart
abstract class OrderRepository {
  Future<List<OrderEntity>> getOrders();
  Future<OrderEntity?> getOrderById(String id);
  Future<OrderEntity?> getPendingPaymentOrder();     // Rule 4.4 check
  Future<bool> hasPendingPaymentBlock();              // Rule 4.4 guard
  Future<OrderEntity> placeOrder({
    required List<OrderItemEntity> items,
    required String paymentMethod,
    required String deliveryAddress,
    String? specialInstructions,
  });
  Future<OrderEntity> cancelOrder(String orderId);
}
```

### 4.3 CatalogRepository
```dart
abstract class CatalogRepository {
  Future<List<CategoryEntity>> getCategories();
  Future<List<ProductEntity>> getProducts({String? categoryId, String? search});
  Future<ProductEntity?> getProductById(String id);
}
```

### 4.4 PaymentRepository
```dart
abstract class PaymentRepository {
  Future<List<PaymentRecord>> getPayments();
  Future<PaymentRecord?> getPaymentByOrderId(String orderId);
  Future<void> initiateOnlinePayment(String orderId, double amount);
  Future<void> confirmPayment(String orderId, String transactionId);
}
```

### 4.5 InvoiceRepository
```dart
abstract class InvoiceRepository {
  Future<List<InvoiceEntity>> getInvoices();
  Future<InvoiceEntity?> getInvoiceById(String id);
  Future<void> downloadInvoice(String invoiceId);
}
```

### 4.6 AddressRepository
```dart
abstract class AddressRepository {
  Future<List<AddressEntity>> getAddresses();
  Future<AddressEntity?> getDefaultAddress();
  Future<void> addAddress(AddressEntity address);
  Future<void> updateAddress(AddressEntity address);
  Future<void> deleteAddress(String id);
  Future<void> setDefaultAddress(String id);
}
```

### 4.7 NotificationRepository
```dart
abstract class NotificationRepository {
  Future<List<NotificationEntity>> getNotifications();
  Stream<List<NotificationEntity>> watchNotifications();
  Future<void> markRead(String notificationId);
  Future<void> markAllRead();
  int get unreadCount;
}
```

### 4.8 ScheduleRepository
```dart
abstract class ScheduleRepository {
  Future<ScheduleConfig> getCurrentSchedule();
  Stream<bool> watchOrderingGate(); // true = OPEN, false = CLOSED
  bool get isOrderingOpen;
  DateTime? get nextOpenAt;
}
```

### 4.9 RetailerRepository
```dart
abstract class RetailerRepository {
  Future<RetailerProfileEntity> getCurrentRetailer();
  Future<void> updateDeliveryAddress(String newAddress);
}
```

---

## 5. Canonical Seed Data

### Retailers (6 seed records)
| ID | Account Code | Business Name | Status | Pending Block |
|---|---|---|---|---|
| ret-001 | YM-ACC-0841 | Om Sai Dairy & Sweets (Ramesh Patil) | APPROVED | YES (₹2,450.00 due) |
| ret-002 | YM-ACC-0842 | Shree Krishna Milk Centre (Sunil Shinde) | APPROVED | NO |
| ret-003 | YM-APP-0901 | Gajanan Daily Needs (Vinod More) | WAITING_APPROVAL | NO |
| ret-004 | YM-ACC-0942 | Sharma General Store (Rajesh Sharma) | SUSPENDED | NO |
| ret-005 | YM-APP-0719 | Balaji Milk Corner (Mahesh Kulkarni) | REJECTED | NO |
| ret-006 | YM-ACC-0610 | Kaveri Dairy Mart (Prakash Jadhav) | DEACTIVATED | NO |

### Products (6 seed SKUs)
| ID | Name | Pack Size | Price | Category |
|---|---|---|---|---|
| prod-001 | Gir Cow Full Cream Milk | 1L Pouch | ₹68.00 | Cow Milk |
| prod-002 | Buffalo Full Cream Gold Milk | 1L Pouch | ₹80.00 | Buffalo Milk |
| prod-003 | Fresh Malai Paneer | 1kg Vacuum Pack | ₹380.00 | Paneer & Butter |
| prod-004 | Spiced Masala Taak (Buttermilk) | 200ml Pouch | ₹15.00 | Curd & Taak |
| prod-005 | Traditional Vedic Cow Ghee | 500ml Glass Jar | ₹650.00 | Artisanal Ghee |
| prod-006 | Cow Milk Dahi (Thick Curd) | 500g Tub | ₹42.00 | Curd & Taak |

### Orders (4 seed records for ret-001)
| Order Code | Status | Payment | Delivery | Total | Method |
|---|---|---|---|---|---|
| YM-2026-8841 | PROCESSING | PENDING | ASSIGNED | ₹2,450.00 | COD |
| YM-2026-8812 | DELIVERED | PAID | DELIVERED | ₹3,168.00 | RAZORPAY |
| YM-2026-8790 | DELIVERED | PAID | DELIVERED | ₹5,820.00 | RAZORPAY |
| YM-2026-8740 | CANCELLED | FAILED | FAILED | ₹866.00 | COD |

---

## 6. Backend Operations Required Per Screen

| Screen | DB Reads | DB Writes | Realtime |
|---|---|---|---|
| SplashScreen | `auth.users` → check session | — | — |
| WelcomeScreen | — | Trigger OTP via MSG91 | — |
| OtpVerificationScreen | — | Verify OTP → `auth.users` | — |
| RetailerRegistrationScreen | — | INSERT `retailers` | — |
| ApprovalPendingScreen | `retailers.approval_status` | — | SUBSCRIBE `retailers` |
| HomeScreen | `retailers`, `orders` (pending block), `ordering_schedules` | — | SUBSCRIBE schedule + orders |
| CatalogScreen | `products`, `categories` | — | — |
| ProductDetailScreen | `products.id` | — | — |
| CartScreen | `products` (prices), `ordering_schedules` | — | SUBSCRIBE schedule |
| CheckoutScreen | `addresses`, `ordering_schedules`, pending payment check | — | — |
| VerifyingPaymentScreen | `payments` (Razorpay status polling) | — | SUBSCRIBE `payments` |
| OrderSuccessScreen | `orders.id` (just placed) | — | — |
| OrdersListScreen | `orders` WHERE retailer_id | — | SUBSCRIBE `orders` |
| OrderDetailScreen | `orders`, `order_items`, `order_status_history` | — | SUBSCRIBE order |
| DeliveryTrackingScreen | `deliveries` (driver_name, driver_phone, status) | — | SUBSCRIBE delivery |
| PaymentHistoryScreen | `payments` WHERE retailer_id | — | — |
| InvoicesListScreen | `invoices` WHERE retailer_id | — | — |
| InvoiceDetailScreen | `invoices`, `invoice_items` | — | — |
| InvoicePreviewScreen | Supabase Storage (PDF URL) | — | — |
| AccountScreen | `profiles`, `retailers` | UPDATE `profiles` | — |
| AddressManagementScreen | `retailer_addresses` | INSERT/UPDATE/DELETE `retailer_addresses` | — |
| BusinessInfoScreen | `retailers` (read-only) | — | — |
| PurchasesScreen | `orders` (analytics aggregate) | — | — |
| NotificationsScreen | `notifications` WHERE recipient | UPDATE `notifications.is_read` | SUBSCRIBE `notifications` |

---

## 7. Business Rules Enforced in Code

1. **Rule 4.4 (Pending Payment Block):** `OrderRepository.hasPendingPaymentBlock()` → checked in `CheckoutScreen`, `HomeScreen` banner, and `CartScreen`. Blocks proceed to checkout if any order has `payment_status = PENDING`.

2. **Ordering Gate:** `ScheduleRepository.watchOrderingGate()` → real-time stream. `CheckoutScreen` and `HomeScreen` subscribe and disable submit actions when gate is `CLOSED`. `MidCheckoutClosedDialog` intercepts if gate closes while checkout is open.

3. **Immutable Item Snapshots:** `OrderItemEntity` stores `productName` (snapshot), `packSize` (snapshot), and `unitPrice` (snapshot at order time). Price changes in catalog do not retroactively affect historical orders.

4. **Non-GST Invoicing:** `InvoiceDetailScreen` and `InvoicePreviewScreen` show no GSTIN, no tax breakdown. Only FSSAI #11524022000189 shown.

5. **Driver visibility only:** `DeliveryTrackingScreen` only displays `driverName` and `driverPhone` — no route or van-fleet details.

6. **Trilingual L10n:** All UI strings use `AppLocalizations.of(context)` with EN/HI/MR translations. Screens tested across all three locales for overflow.

---

## 8. Notes for Database Design

- `RetailerApprovalStatus` needs `DEACTIVATED` as a valid DB enum value (present in Flutter but absent from some admin TypeScript contracts)
- `PaymentLifecycleStatus.partiallyRefunded` exists in Flutter enum but no matching admin contract state — needs resolution
- `deliveryReference` in Flutter orders = `deliveryConsignmentId` in admin — same field, different names
- `OrderEntity.paymentMethod` uses `'RAZORPAY_ONLINE'` in Flutter vs `'ONLINE'` in admin TypeScript — needs normalization
- Address management stores multiple addresses per retailer (not just one delivery address in profile) — requires separate `retailer_addresses` table
- `orderStatusHistory` stored as `List<OrderStatusHistoryEntry>` in Flutter, but admin has richer `OrderStatusHistoryItem` with `adminId`, `adminName`, `statusType` — backend should use a unified `order_status_history` table covering all three triad dimensions
