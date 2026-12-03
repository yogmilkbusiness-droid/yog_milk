import 'package:supabase_flutter/supabase_flutter.dart';
import '../mock_engine/contracts/auth_repository.dart';
import '../mock_engine/contracts/retailer_repository.dart';
import 'phone_utils.dart';

/// Live Supabase-backed authentication and retailer registration repository.
///
/// Uses Supabase Phone Auth (`signInWithOtp` / `verifyOTP`) and PostgreSQL
/// tables `public.profiles` and `public.retailers` under RLS.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<OtpRequestResult> requestOtp({
    required String countryCode,
    required String nationalNumber,
  }) async {
    final phoneE164 = PhoneUtils.normalizeToE164(
      countryCode: countryCode,
      nationalNumber: nationalNumber,
    );

    await _client.auth.signInWithOtp(
      phone: phoneE164,
      shouldCreateUser: true,
    );

    return OtpRequestResult(
      phoneE164: phoneE164,
      maskedPhone: PhoneUtils.maskPhone(phoneE164),
      resendCooldownSeconds: 30,
      otpExpirySeconds: 300,
      devOnlyMockOtp: '',
    );
  }

  @override
  Future<OtpRequestResult> resendOtp({
    required String phoneE164,
  }) async {
    await _client.auth.signInWithOtp(
      phone: phoneE164,
      shouldCreateUser: true,
    );

    return OtpRequestResult(
      phoneE164: phoneE164,
      maskedPhone: PhoneUtils.maskPhone(phoneE164),
      resendCooldownSeconds: 30,
      otpExpirySeconds: 300,
      devOnlyMockOtp: '',
    );
  }

  @override
  Future<OtpVerifyResult> verifyOtp({
    required String phoneE164,
    required String otp,
  }) async {
    try {
      final response = await _client.auth.verifyOTP(
        phone: phoneE164,
        token: otp.trim(),
        type: OtpType.sms,
      );

      final user = response.user ?? _client.auth.currentUser;
      if (user == null) {
        return OtpVerifyResult(
          success: false,
          phoneE164: phoneE164,
          error: OtpVerificationError.invalidOtp,
          errorMessage: 'Verification did not return an authenticated session.',
        );
      }

      final profile = await findCurrentRetailer(
        userId: user.id,
        phoneE164: user.phone ?? phoneE164,
      );

      return OtpVerifyResult(
        success: true,
        phoneE164: user.phone ?? phoneE164,
        existingProfile: profile,
      );
    } on AuthException catch (e) {
      return OtpVerifyResult(
        success: false,
        phoneE164: phoneE164,
        error: mapAuthExceptionToOtpError(e),
        errorMessage: e.message,
      );
    } catch (e) {
      return OtpVerifyResult(
        success: false,
        phoneE164: phoneE164,
        error: OtpVerificationError.networkError,
        errorMessage: e.toString(),
      );
    }
  }

  @override
  Future<RetailerProfileEntity?> findRetailerByPhone(String phoneE164) async {
    final userId = _client.auth.currentUser?.id;
    return findCurrentRetailer(userId: userId, phoneE164: phoneE164);
  }

  /// Looks up the authenticated retailer's profile by `user_id` (primary RLS key)
  /// with an optional phone fallback for legacy seeded accounts.
  Future<RetailerProfileEntity?> findCurrentRetailer({
    String? userId,
    String? phoneE164,
  }) async {
    final uid = userId ?? _client.auth.currentUser?.id;
    if (uid != null && uid.isNotEmpty) {
      final row = await _client
          .from('retailers')
          .select()
          .eq('user_id', uid)
          .maybeSingle();
      if (row != null) {
        return mapRetailerRow(row);
      }
    }

    if (phoneE164 != null && phoneE164.isNotEmpty) {
      final row = await _client
          .from('retailers')
          .select()
          .eq('phone', phoneE164)
          .maybeSingle();
      if (row != null) {
        return mapRetailerRow(row);
      }
    }

    return null;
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
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('Cannot register retailer without an active session.');
    }

    // Duplicate-safe guard: return existing retailer record if already created.
    final existing = await findCurrentRetailer(
      userId: user.id,
      phoneE164: verifiedPhoneE164,
    );
    if (existing != null) {
      return existing;
    }

    final cleanEmail = email?.trim();
    final cleanFssai = fssaiNumber?.trim();

    await _client.from('profiles').upsert(
      {
        'id': user.id,
        'full_name': ownerName.trim(),
        'phone': verifiedPhoneE164,
        if (cleanEmail != null && cleanEmail.isNotEmpty) 'email': cleanEmail,
      },
      onConflict: 'id',
    );

    final inserted = await _client
        .from('retailers')
        .insert({
          'user_id': user.id,
          'business_name': businessName.trim(),
          'owner_name': ownerName.trim(),
          'phone': verifiedPhoneE164,
          if (cleanEmail != null && cleanEmail.isNotEmpty) 'email': cleanEmail,
          'business_type': businessType,
          if (cleanFssai != null && cleanFssai.isNotEmpty)
            'fssai_number': cleanFssai,
          'shop_address': shopAddress.trim(),
          'delivery_address': deliveryAddress.trim(),
          'city': city.trim(),
          'district': district.trim(),
          'state': state.trim(),
          'pincode': pincode.trim(),
          'area': area.trim(),
          'approval_status': 'APPROVED',
          'has_pending_payment_block': false,
        })
        .select()
        .single();

    return mapRetailerRow(inserted);
  }

  @override
  Future<RetailerProfileEntity> updateFssaiNumber({
    required String retailerId,
    String? fssaiNumber,
  }) async {
    final clean = fssaiNumber?.trim();
    final updated = await _client
        .from('retailers')
        .update({'fssai_number': (clean == null || clean.isEmpty) ? null : clean})
        .eq('id', retailerId)
        .select()
        .single();
    return mapRetailerRow(updated);
  }

  @override
  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  /// Maps Supabase `AuthException` to the app's `OtpVerificationError` enum.
  static OtpVerificationError mapAuthExceptionToOtpError(AuthException e) {
    final msg = e.message.toLowerCase();
    final code = e.statusCode ?? '';
    if (msg.contains('expired')) {
      return OtpVerificationError.expiredOtp;
    }
    if (code == '429' ||
        msg.contains('rate') ||
        msg.contains('too many') ||
        msg.contains('limit')) {
      return OtpVerificationError.tooManyAttempts;
    }
    if (msg.contains('invalid') ||
        msg.contains('token') ||
        msg.contains('otp')) {
      return OtpVerificationError.invalidOtp;
    }
    return OtpVerificationError.networkError;
  }

  /// Maps a `public.retailers` row to `RetailerProfileEntity`.
  static RetailerProfileEntity mapRetailerRow(Map<String, dynamic> row) {
    return RetailerProfileEntity(
      id: row['id'] as String,
      accountCode: row['account_code'] as String?,
      businessName: (row['business_name'] as String?) ?? '',
      ownerName: (row['owner_name'] as String?) ?? '',
      phone: (row['phone'] as String?) ?? '',
      email: row['email'] as String?,
      businessType: row['business_type'] as String?,
      fssaiNumber: row['fssai_number'] as String?,
      shopAddress: row['shop_address'] as String?,
      city: (row['city'] as String?) ?? '',
      district: row['district'] as String?,
      state: row['state'] as String?,
      pincode: row['pincode'] as String?,
      area: (row['area'] as String?) ?? '',
      deliveryAddress: (row['delivery_address'] as String?) ?? '',
      approvalStatus: parseApprovalStatus(row['approval_status'] as String?),
      hasPendingPaymentBlock:
          (row['has_pending_payment_block'] as bool?) ?? false,
      holdReason: row['hold_reason'] as String?,
    );
  }

  /// Maps PostgreSQL `retailer_approval_status` enum values to `RetailerApprovalStatus`.
  static RetailerApprovalStatus parseApprovalStatus(String? raw) {
    switch ((raw ?? '').toUpperCase()) {
      case 'APPROVED':
      case 'WAITING_APPROVAL':
        return RetailerApprovalStatus.approved;
      case 'REJECTED':
        return RetailerApprovalStatus.rejected;
      case 'SUSPENDED':
        return RetailerApprovalStatus.suspended;
      case 'ON_HOLD':
        return RetailerApprovalStatus.onHold;
      case 'BLOCKED':
        return RetailerApprovalStatus.blocked;
      case 'DEACTIVATED':
        return RetailerApprovalStatus.deactivated;
      default:
        return RetailerApprovalStatus.waitingApproval;
    }
  }
}
