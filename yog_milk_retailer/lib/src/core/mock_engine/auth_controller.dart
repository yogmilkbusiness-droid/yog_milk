import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'contracts/auth_repository.dart';
import 'contracts/retailer_repository.dart';
import 'mock_auth_repository.dart';
import 'persistence/mock_storage_service.dart';
import 'seed/mock_retailers.dart';

enum AuthStatus {
  unauthenticated,
  otpPending,
  profileIncomplete,
  pendingApproval,
  approved, // ACTIVE
  suspended, // SUSPENDED / ON_HOLD
  rejected, // REJECTED
  deactivated, // DEACTIVATED
}

class AuthState {
  final AuthStatus status;
  final RetailerProfileEntity? profile;
  final String? pendingPhoneE164;
  final String? maskedPhone;
  final String? verifiedPhoneE164;
  final int resendCooldownSeconds;
  final int otpExpirySeconds;
  final bool isLoading;
  final String? errorMessage;
  final OtpVerificationError otpError;
  final bool isFirstLaunch;

  const AuthState({
    required this.status,
    this.profile,
    this.pendingPhoneE164,
    this.maskedPhone,
    this.verifiedPhoneE164,
    this.resendCooldownSeconds = 30,
    this.otpExpirySeconds = 300,
    this.isLoading = false,
    this.errorMessage,
    this.otpError = OtpVerificationError.none,
    this.isFirstLaunch = false,
  });

  bool get isAuthenticated => status == AuthStatus.approved;
  bool get isWaitingApproval => status == AuthStatus.pendingApproval;
  bool get isOnHold =>
      status == AuthStatus.suspended ||
      status == AuthStatus.rejected ||
      status == AuthStatus.deactivated;
  bool get isOtpPending => status == AuthStatus.otpPending;
  bool get needsRegistration => status == AuthStatus.profileIncomplete;

  AuthState copyWith({
    AuthStatus? status,
    RetailerProfileEntity? profile,
    bool clearProfile = false,
    String? pendingPhoneE164,
    String? maskedPhone,
    String? verifiedPhoneE164,
    int? resendCooldownSeconds,
    int? otpExpirySeconds,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    OtpVerificationError? otpError,
    bool? isFirstLaunch,
  }) {
    return AuthState(
      status: status ?? this.status,
      profile: clearProfile ? null : (profile ?? this.profile),
      pendingPhoneE164: pendingPhoneE164 ?? this.pendingPhoneE164,
      maskedPhone: maskedPhone ?? this.maskedPhone,
      verifiedPhoneE164: verifiedPhoneE164 ?? this.verifiedPhoneE164,
      resendCooldownSeconds:
          resendCooldownSeconds ?? this.resendCooldownSeconds,
      otpExpirySeconds: otpExpirySeconds ?? this.otpExpirySeconds,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      otpError: otpError ?? this.otpError,
      isFirstLaunch: isFirstLaunch ?? this.isFirstLaunch,
    );
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return MockAuthRepository();
});

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthRepository _repo;

  AuthNotifier(this._repo)
      : super(
          AuthState(
            status: AuthStatus.approved,
            profile: mockRetailerApproved,
            verifiedPhoneE164: '+919822012345',
            isFirstLaunch: false,
          ),
        ) {
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final savedId = await MockStorageService.getActiveRetailerId();
    if (savedId != null && savedId.isNotEmpty) {
      final match = allSeedRetailers.cast<RetailerProfileEntity?>().firstWhere(
            (r) => r?.id == savedId,
            orElse: () => null,
          );
      if (match != null) {
        selectMockScenario(match);
      }
    }
  }

  static AuthStatus _mapApprovalStatus(RetailerApprovalStatus approvalStatus) {
    switch (approvalStatus) {
      case RetailerApprovalStatus.approved:
        return AuthStatus.approved;
      case RetailerApprovalStatus.waitingApproval:
        return AuthStatus.pendingApproval;
      case RetailerApprovalStatus.rejected:
        return AuthStatus.rejected;
      case RetailerApprovalStatus.deactivated:
        return AuthStatus.deactivated;
      case RetailerApprovalStatus.suspended:
      case RetailerApprovalStatus.onHold:
      case RetailerApprovalStatus.blocked:
        return AuthStatus.suspended;
    }
  }

  /// Step 1: Request OTP for a validated phone number (Mock Supabase + MSG91 flow).
  Future<bool> requestOtp({
    required String countryCode,
    required String nationalNumber,
  }) async {
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      otpError: OtpVerificationError.none,
    );

    try {
      final result = await _repo.requestOtp(
        countryCode: countryCode,
        nationalNumber: nationalNumber,
      );
      state = state.copyWith(
        status: AuthStatus.otpPending,
        pendingPhoneE164: result.phoneE164,
        maskedPhone: result.maskedPhone,
        resendCooldownSeconds: result.resendCooldownSeconds,
        otpExpirySeconds: result.otpExpirySeconds,
        isLoading: false,
        clearError: true,
      );
      return true;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to send verification code. Please try again.',
      );
      return false;
    }
  }

  /// Step 2: Resend OTP respecting cooldown.
  Future<bool> resendOtp() async {
    final phone = state.pendingPhoneE164;
    if (phone == null) return false;

    state = state.copyWith(
      isLoading: true,
      clearError: true,
      otpError: OtpVerificationError.none,
    );

    try {
      final result = await _repo.resendOtp(phoneE164: phone);
      state = state.copyWith(
        resendCooldownSeconds: result.resendCooldownSeconds,
        otpExpirySeconds: result.otpExpirySeconds,
        isLoading: false,
      );
      return true;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to resend OTP. Please try again.',
      );
      return false;
    }
  }

  /// Step 3: Verify 6-digit OTP and resolve retailer profile / account status.
  Future<AuthStatus?> verifyOtp(String otp) async {
    final phone = state.pendingPhoneE164;
    if (phone == null) return null;

    state = state.copyWith(
      isLoading: true,
      clearError: true,
      otpError: OtpVerificationError.none,
    );

    final result = await _repo.verifyOtp(phoneE164: phone, otp: otp);
    if (!result.success) {
      state = state.copyWith(
        isLoading: false,
        otpError: result.error,
        errorMessage: result.errorMessage ?? 'Invalid OTP.',
      );
      return null;
    }

    final existing = result.existingProfile;
    if (existing == null) {
      state = state.copyWith(
        status: AuthStatus.profileIncomplete,
        clearProfile: true,
        verifiedPhoneE164: result.phoneE164,
        isLoading: false,
        clearError: true,
        otpError: OtpVerificationError.none,
      );
      return AuthStatus.profileIncomplete;
    }

    final resolvedStatus = _mapApprovalStatus(existing.approvalStatus);
    state = state.copyWith(
      status: resolvedStatus,
      profile: existing,
      verifiedPhoneE164: result.phoneE164,
      isLoading: false,
      clearError: true,
      otpError: OtpVerificationError.none,
    );
    await MockStorageService.saveActiveRetailerId(existing.id);
    return resolvedStatus;
  }

  /// Allow returning to phone input to change mobile number.
  void changePhoneNumber() {
    state = state.copyWith(
      status: AuthStatus.unauthenticated,
      clearProfile: true,
      clearError: true,
      otpError: OtpVerificationError.none,
      isLoading: false,
    );
  }

  /// QA / Stakeholder Mock Scenario Switcher (replaces legacy Mock Google Sheet).
  void selectMockScenario(RetailerProfileEntity selectedAccount) {
    final resolvedStatus = _mapApprovalStatus(selectedAccount.approvalStatus);
    state = state.copyWith(
      status: resolvedStatus,
      profile: selectedAccount,
      verifiedPhoneE164: selectedAccount.phone,
      clearError: true,
      isLoading: false,
    );
    MockStorageService.saveActiveRetailerId(selectedAccount.id);
  }

  /// Register new retailer profile (always enters PENDING_APPROVAL).
  Future<void> registerRetailer({
    required String businessName,
    required String ownerName,
    required String phone,
    String? email,
    String businessType = 'Dairy Parlor',
    String? fssaiNumber,
    String? shopAddress,
    required String deliveryAddress,
    required String city,
    String district = 'Pune',
    String stateName = 'Maharashtra',
    String pincode = '411004',
    required String area,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);

    final verifiedPhone = state.verifiedPhoneE164 ?? phone;
    final newProfile = await _repo.registerRetailer(
      businessName: businessName,
      ownerName: ownerName,
      verifiedPhoneE164: verifiedPhone,
      email: email,
      businessType: businessType,
      fssaiNumber: fssaiNumber,
      shopAddress: shopAddress ?? deliveryAddress,
      deliveryAddress: deliveryAddress,
      city: city,
      district: district,
      state: stateName,
      pincode: pincode,
      area: area,
    );

    state = state.copyWith(
      status: AuthStatus.pendingApproval,
      profile: newProfile,
      isLoading: false,
    );
    await MockStorageService.saveActiveRetailerId(newProfile.id);
  }

  Future<void> signOut() async {
    await _repo.signOut();
    await MockStorageService.clearActiveRetailerId();
    state = const AuthState(
      status: AuthStatus.unauthenticated,
      profile: null,
      isFirstLaunch: false,
    );
  }

  /// Toggle simulated pending debt block for Rule 4.4 testing.
  void setPendingPaymentBlock(bool hasBlock) {
    if (state.profile != null) {
      final p = state.profile!;
      final updated = RetailerProfileEntity(
        id: p.id,
        accountCode: p.accountCode,
        businessName: p.businessName,
        ownerName: p.ownerName,
        phone: p.phone,
        email: p.email,
        businessType: p.businessType,
        fssaiNumber: p.fssaiNumber,
        shopAddress: p.shopAddress,
        city: p.city,
        district: p.district,
        state: p.state,
        pincode: p.pincode,
        area: p.area,
        deliveryAddress: p.deliveryAddress,
        approvalStatus: p.approvalStatus,
        hasPendingPaymentBlock: hasBlock,
        holdReason: p.holdReason,
      );
      state = state.copyWith(profile: updated);
    }
  }
}

final authControllerProvider = StateNotifierProvider<AuthNotifier, AuthState>((
  ref,
) {
  final repo = ref.watch(authRepositoryProvider);
  return AuthNotifier(repo);
});
