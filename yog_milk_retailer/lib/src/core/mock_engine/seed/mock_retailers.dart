import '../contracts/retailer_repository.dart';

/// Authentic seed retailers in Western Maharashtra (Pune, Satara, Kolhapur).
final mockRetailerApproved = RetailerProfileEntity(
  id: 'ret-001',
  accountCode: 'YM-ACC-0841',
  businessName: 'Om Sai Dairy & Sweets',
  ownerName: 'Ramesh Patil',
  phone: '+91 98220 12345',
  email: 'ramesh.patil@omsaidairy.in',
  businessType: 'Dairy Parlor & Sweet Mart',
  fssaiNumber: '21522026000412',
  shopAddress: 'Shop No. 4, Anand Nagar, Paud Road',
  city: 'Pune',
  district: 'Pune',
  state: 'Maharashtra',
  pincode: '411038',
  area: 'Kothrud',
  deliveryAddress: 'Shop No. 4, Anand Nagar, Paud Road, Kothrud, Pune 411038',
  approvalStatus: RetailerApprovalStatus.approved,
  hasPendingPaymentBlock:
      true, // Has pending COD on Order #YM-2026-8841 (₹2,450.00)
);

final mockRetailerClean = RetailerProfileEntity(
  id: 'ret-002',
  accountCode: 'YM-ACC-0842',
  businessName: 'Shree Krishna Milk Centre',
  ownerName: 'Sunil Shinde',
  phone: '+91 98220 54321',
  email: 'sunil@krishnamilk.in',
  businessType: 'Dairy Parlor',
  fssaiNumber: '21522026000518',
  shopAddress: 'Booth 12, Gadital Chowk',
  city: 'Pune',
  district: 'Pune',
  state: 'Maharashtra',
  pincode: '411028',
  area: 'Hadapsar',
  deliveryAddress: 'Booth 12, Gadital Chowk, Hadapsar, Pune 411028',
  approvalStatus: RetailerApprovalStatus.approved,
  hasPendingPaymentBlock: false, // Clean account, no pending payments
);

final mockRetailerPendingApproval = RetailerProfileEntity(
  id: 'ret-003',
  accountCode: 'YM-APP-0901',
  businessName: 'Gajanan Daily Needs',
  ownerName: 'Vinod More',
  phone: '+91 98220 99887',
  businessType: 'Kirana & Daily Needs',
  fssaiNumber: '21524022000741',
  shopAddress: 'Dutta Mandir Road, Wakad',
  city: 'Pune',
  district: 'Pune',
  state: 'Maharashtra',
  pincode: '411057',
  area: 'Wakad',
  deliveryAddress: 'Dutta Mandir Road, Wakad, Pune 411057',
  approvalStatus: RetailerApprovalStatus.waitingApproval,
  hasPendingPaymentBlock: false,
);

final mockRetailerOnHold = RetailerProfileEntity(
  id: 'ret-004',
  accountCode: 'YM-ACC-0942',
  businessName: 'Sharma General Store',
  ownerName: 'Rajesh Sharma',
  phone: '+91 98220 33445',
  businessType: 'General Store & Dairy',
  shopAddress: 'Shop 8, Manik Baug, Sinhagad Road',
  city: 'Pune',
  district: 'Pune',
  state: 'Maharashtra',
  pincode: '411051',
  area: 'Sinhagad Road',
  deliveryAddress: 'Shop 8, Manik Baug, Sinhagad Road, Pune 411051',
  approvalStatus: RetailerApprovalStatus.suspended,
  hasPendingPaymentBlock: false,
  holdReason:
      'Morning route restructuring in your sector / pending cold-chain verification.',
);

final mockRetailerRejected = RetailerProfileEntity(
  id: 'ret-005',
  accountCode: 'YM-APP-0719',
  businessName: 'Balaji Milk Corner',
  ownerName: 'Mahesh Kulkarni',
  phone: '+91 98220 11111',
  businessType: 'Milk Parlor',
  shopAddress: 'Near Bus Stand, Karad Road',
  city: 'Satara',
  district: 'Satara',
  state: 'Maharashtra',
  pincode: '415001',
  area: 'Satara Central',
  deliveryAddress: 'Near Bus Stand, Karad Road, Satara 415001',
  approvalStatus: RetailerApprovalStatus.rejected,
  hasPendingPaymentBlock: false,
  holdReason:
      'FSSAI license document could not be verified. Please contact YOG MILK onboarding desk.',
);

final mockRetailerDeactivated = RetailerProfileEntity(
  id: 'ret-006',
  accountCode: 'YM-ACC-0610',
  businessName: 'Kaveri Dairy Mart',
  ownerName: 'Prakash Jadhav',
  phone: '+91 98220 22222',
  businessType: 'Dairy Parlor',
  shopAddress: 'Rajarampuri 4th Lane',
  city: 'Kolhapur',
  district: 'Kolhapur',
  state: 'Maharashtra',
  pincode: '416008',
  area: 'Rajarampuri',
  deliveryAddress: 'Rajarampuri 4th Lane, Kolhapur 416008',
  approvalStatus: RetailerApprovalStatus.deactivated,
  hasPendingPaymentBlock: false,
  holdReason:
      'Account deactivated due to prolonged inactivity (> 90 days without dawn orders).',
);

final List<RetailerProfileEntity> allSeedRetailers = [
  mockRetailerApproved,
  mockRetailerClean,
  mockRetailerPendingApproval,
  mockRetailerOnHold,
  mockRetailerRejected,
  mockRetailerDeactivated,
];
