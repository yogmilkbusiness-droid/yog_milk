enum RetailerApprovalStatus {
  approved, // Maps to ACTIVE
  waitingApproval, // Maps to PENDING_APPROVAL
  blocked, // Legacy / debt or admin block
  onHold, // Legacy / route hold (maps to SUSPENDED/ON_HOLD)
  rejected, // Maps to REJECTED
  suspended, // Maps to SUSPENDED
  deactivated, // Maps to DEACTIVATED
}

class RetailerProfileEntity {
  final String id;
  final String? accountCode; // e.g. "YM-ACC-0942"
  final String businessName; // e.g. "Om Sai Dairy & Sweets"
  final String ownerName; // e.g. "Ramesh Patil"
  final String phone; // Normalized format e.g. "+91 98220 12345"
  final String? email;
  final String? businessType; // Dairy Parlor, Kirana Store, Sweet Mart, Institutional
  final String? fssaiNumber;
  final String? shopAddress;
  final String city; // "Pune"
  final String? district;
  final String? state;
  final String? pincode;
  final String area; // "Kothrud"
  final String deliveryAddress;
  final RetailerApprovalStatus approvalStatus;
  final bool hasPendingPaymentBlock;
  final String? holdReason;

  const RetailerProfileEntity({
    required this.id,
    this.accountCode,
    required this.businessName,
    required this.ownerName,
    required this.phone,
    this.email,
    this.businessType,
    this.fssaiNumber,
    this.shopAddress,
    required this.city,
    this.district,
    this.state,
    this.pincode,
    required this.area,
    required this.deliveryAddress,
    required this.approvalStatus,
    required this.hasPendingPaymentBlock,
    this.holdReason,
  });

  bool get isActive => approvalStatus == RetailerApprovalStatus.approved;
  bool get isPendingApproval =>
      approvalStatus == RetailerApprovalStatus.waitingApproval;
  bool get isRejected => approvalStatus == RetailerApprovalStatus.rejected;
  bool get isSuspended =>
      approvalStatus == RetailerApprovalStatus.suspended ||
      approvalStatus == RetailerApprovalStatus.onHold ||
      approvalStatus == RetailerApprovalStatus.blocked;
  bool get isDeactivated =>
      approvalStatus == RetailerApprovalStatus.deactivated;
}

abstract class RetailerRepository {
  Future<RetailerProfileEntity> getCurrentRetailer();
  Future<void> updateDeliveryAddress(String newAddress);
}
