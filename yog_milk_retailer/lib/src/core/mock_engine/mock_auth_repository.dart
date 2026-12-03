import 'contracts/auth_repository.dart';
import 'contracts/retailer_repository.dart';
import 'mock_latency.dart';
import 'seed/mock_retailers.dart';

/// Phase 4 Mock Authentication Repository.
/// Simulates Supabase Phone Auth + MSG91 OTP flow strictly in-memory.
/// Replace this implementation with SupabaseAuthRepository during backend integration.
class MockAuthRepository implements AuthRepository {
  /// Clearly documented development-only OTP for UI testing.
  static const String devValidOtp = '123456';

  /// Reserved test OTP that simulates an expired OTP response.
  static const String devExpiredOtp = '000000';

  /// Default resend cooldown matching planned Supabase Phone Auth interval.
  static const int defaultResendCooldownSeconds = 30;

  /// Default OTP validity window (5 minutes = 300s).
  static const int defaultOtpExpirySeconds = 300;

  final List<RetailerProfileEntity> _retailers = List.from(allSeedRetailers);
  final Map<String, int> _attemptCounts = {};

  /// Normalizes phone digits into Indian E.164 format (+91XXXXXXXXXX) or `+<cc><digits>`.
  static String normalizeToE164(String countryCode, String rawNumber) {
    final digitsOnly = rawNumber.replaceAll(RegExp(r'\D'), '');
    final cleanCode = countryCode.startsWith('+') ? countryCode : '+$countryCode';
    if (cleanCode == '+91' && digitsOnly.length > 10 && digitsOnly.startsWith('91')) {
      return '+$digitsOnly';
    }
    return '$cleanCode$digitsOnly';
  }

  /// Validates a 10-digit Indian mobile number starting with 6-9.
  static bool isValidIndianMobile(String rawNumber) {
    final digitsOnly = rawNumber.replaceAll(RegExp(r'\D'), '');
    return RegExp(r'^[6-9]\d{9}$').hasMatch(digitsOnly);
  }

  /// Masks an E.164 phone number for UI display (e.g. +91 XXXXXXX345).
  static String maskPhone(String phoneE164) {
    final digits = phoneE164.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 10) {
      final last3 = digits.substring(digits.length - 3);
      return '+91 XXXXXXX$last3';
    }
    return phoneE164;
  }

  static String _digitsTail10(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 10) {
      return digits.substring(digits.length - 10);
    }
    return digits;
  }

  @override
  Future<OtpRequestResult> requestOtp({
    required String countryCode,
    required String nationalNumber,
  }) async {
    await mockLatency(minMs: 300, maxMs: 450);

    final phoneE164 = normalizeToE164(countryCode, nationalNumber);
    _attemptCounts[phoneE164] = 0;

    return OtpRequestResult(
      phoneE164: phoneE164,
      maskedPhone: maskPhone(phoneE164),
      resendCooldownSeconds: defaultResendCooldownSeconds,
      otpExpirySeconds: defaultOtpExpirySeconds,
      devOnlyMockOtp: devValidOtp,
    );
  }

  @override
  Future<OtpRequestResult> resendOtp({required String phoneE164}) async {
    await mockLatency(minMs: 250, maxMs: 400);
    _attemptCounts[phoneE164] = 0;

    return OtpRequestResult(
      phoneE164: phoneE164,
      maskedPhone: maskPhone(phoneE164),
      resendCooldownSeconds: defaultResendCooldownSeconds,
      otpExpirySeconds: defaultOtpExpirySeconds,
      devOnlyMockOtp: devValidOtp,
    );
  }

  @override
  Future<OtpVerifyResult> verifyOtp({
    required String phoneE164,
    required String otp,
  }) async {
    await mockLatency(minMs: 300, maxMs: 500);

    final trimmedOtp = otp.trim();
    if (trimmedOtp == devExpiredOtp) {
      return OtpVerifyResult(
        success: false,
        phoneE164: phoneE164,
        error: OtpVerificationError.expiredOtp,
        errorMessage: 'This verification code has expired. Please request a new OTP.',
      );
    }

    if (trimmedOtp != devValidOtp) {
      final attempts = (_attemptCounts[phoneE164] ?? 0) + 1;
      _attemptCounts[phoneE164] = attempts;
      if (attempts >= 5) {
        return OtpVerifyResult(
          success: false,
          phoneE164: phoneE164,
          error: OtpVerificationError.tooManyAttempts,
          errorMessage: 'Too many incorrect attempts. Please resend a new OTP.',
        );
      }
      return OtpVerifyResult(
        success: false,
        phoneE164: phoneE164,
        error: OtpVerificationError.invalidOtp,
        errorMessage: 'Incorrect 6-digit verification code. Please check and try again.',
      );
    }

    final existing = await findRetailerByPhone(phoneE164);
    return OtpVerifyResult(
      success: true,
      phoneE164: phoneE164,
      existingProfile: existing,
    );
  }

  @override
  Future<RetailerProfileEntity?> findRetailerByPhone(String phoneE164) async {
    final targetTail = _digitsTail10(phoneE164);
    try {
      return _retailers.firstWhere(
        (r) => _digitsTail10(r.phone) == targetTail,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<RetailerProfileEntity> registerRetailer({
    required String businessName,
    required String ownerName,
    required String verifiedPhoneE164,
    String? email,
    required String businessType,
    String? fssaiNumber,
    required String shopAddress,
    required String deliveryAddress,
    required String city,
    required String district,
    required String state,
    required String pincode,
    required String area,
  }) async {
    await mockLatency(minMs: 350, maxMs: 500);

    // Prevent duplicate profile creation for same verified phone
    final existing = await findRetailerByPhone(verifiedPhoneE164);
    if (existing != null) {
      return existing;
    }

    final tail = _digitsTail10(verifiedPhoneE164);
    final formattedPhone = tail.length == 10
        ? '+91 ${tail.substring(0, 5)} ${tail.substring(5)}'
        : verifiedPhoneE164;

    final newProfile = RetailerProfileEntity(
      id: 'ret-${DateTime.now().millisecondsSinceEpoch}',
      accountCode: 'YM-APP-${1000 + _retailers.length}',
      businessName: businessName,
      ownerName: ownerName,
      phone: formattedPhone,
      email: email,
      businessType: businessType,
      fssaiNumber: fssaiNumber,
      shopAddress: shopAddress,
      city: city,
      district: district,
      state: state,
      pincode: pincode,
      area: area,
      deliveryAddress: deliveryAddress,
      approvalStatus: RetailerApprovalStatus.approved,
      hasPendingPaymentBlock: false,
    );

    _retailers.add(newProfile);
    return newProfile;
  }

  @override
  Future<RetailerProfileEntity> updateFssaiNumber({
    required String retailerId,
    String? fssaiNumber,
  }) async {
    await mockLatency(minMs: 200, maxMs: 350);
    final idx = _retailers.indexWhere((r) => r.id == retailerId);
    final clean = fssaiNumber?.trim();
    final nextVal = (clean == null || clean.isEmpty) ? null : clean;
    if (idx >= 0) {
      final r = _retailers[idx];
      final updated = RetailerProfileEntity(
        id: r.id,
        accountCode: r.accountCode,
        businessName: r.businessName,
        ownerName: r.ownerName,
        phone: r.phone,
        email: r.email,
        businessType: r.businessType,
        fssaiNumber: nextVal,
        shopAddress: r.shopAddress,
        city: r.city,
        district: r.district,
        state: r.state,
        pincode: r.pincode,
        area: r.area,
        deliveryAddress: r.deliveryAddress,
        approvalStatus: r.approvalStatus,
        hasPendingPaymentBlock: r.hasPendingPaymentBlock,
        holdReason: r.holdReason,
      );
      _retailers[idx] = updated;
      return updated;
    }
    return _retailers.first;
  }

  @override
  Future<void> signOut() async {
    await mockLatency(minMs: 150, maxMs: 250);
  }
}
