import 'retailer_repository.dart';

enum OtpVerificationError {
  none,
  invalidOtp,
  expiredOtp,
  tooManyAttempts,
  networkError,
}

class OtpRequestResult {
  final String phoneE164; // e.g. +919822012345
  final String maskedPhone; // e.g. +91 XXXXXXX345
  final int resendCooldownSeconds;
  final int otpExpirySeconds;
  final String devOnlyMockOtp; // Clearly documented dev-only mock OTP

  const OtpRequestResult({
    required this.phoneE164,
    required this.maskedPhone,
    required this.resendCooldownSeconds,
    required this.otpExpirySeconds,
    required this.devOnlyMockOtp,
  });
}

class OtpVerifyResult {
  final bool success;
  final String phoneE164;
  final RetailerProfileEntity? existingProfile;
  final OtpVerificationError error;
  final String? errorMessage;

  const OtpVerifyResult({
    required this.success,
    required this.phoneE164,
    this.existingProfile,
    this.error = OtpVerificationError.none,
    this.errorMessage,
  });
}

/// Abstract authentication contract designed for clean replacement
/// with Supabase Phone Auth + MSG91 Send SMS Hook in the backend phase.
abstract class AuthRepository {
  Future<OtpRequestResult> requestOtp({
    required String countryCode,
    required String nationalNumber,
  });

  Future<OtpVerifyResult> verifyOtp({
    required String phoneE164,
    required String otp,
  });

  Future<OtpRequestResult> resendOtp({
    required String phoneE164,
  });

  Future<RetailerProfileEntity?> findRetailerByPhone(String phoneE164);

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
  });

  Future<RetailerProfileEntity> updateFssaiNumber({
    required String retailerId,
    String? fssaiNumber,
  });

  Future<void> signOut();
}

