import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import '../auth/supabase_auth_repository.dart';
import '../notifications/fcm_service.dart';
import '../notifications/supabase_notification_repository.dart';
import '../supabase/supabase_config.dart';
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
  final client = SupabaseBootstrap.clientOrNull;
  if (client != null) {
    return SupabaseAuthRepository(client);
  }
  return MockAuthRepository();
});

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthRepository _repo;
  final sb.SupabaseClient? _supabase;
  StreamSubscription<sb.AuthState>? _authSubscription;
  sb.RealtimeChannel? _retailerChannel;
  String? _subscribedUserId;

  AuthNotifier(this._repo, {sb.SupabaseClient? supabaseClient})
      : _supabase = supabaseClient ?? SupabaseBootstrap.clientOrNull,
        super(
          AuthState(
            status: AuthStatus.unauthenticated,
            isLoading:
                (supabaseClient ?? SupabaseBootstrap.clientOrNull) != null,
            isFirstLaunch: false,
          ),
        ) {
    _initialize();
  }

  void _initialize() {
    if (_supabase != null) {
      _authSubscription = _supabase.auth.onAuthStateChange.listen((data) {
        final event = data.event;
        if (event == sb.AuthChangeEvent.signedOut) {
          _unsubscribeRetailerRealtime();
          state = const AuthState(
            status: AuthStatus.unauthenticated,
            profile: null,
            isFirstLaunch: false,
          );
        } else if (event == sb.AuthChangeEvent.signedIn ||
            event == sb.AuthChangeEvent.tokenRefreshed ||
            event == sb.AuthChangeEvent.userUpdated) {
          if (state.status == AuthStatus.unauthenticated ||
              state.status == AuthStatus.otpPending) {
            // Avoid interrupting active verifyOtp call if already updating.
            if (!state.isLoading) {
              restoreSession();
            }
          }
        }
      });
      restoreSession();
    } else if (_repo is MockAuthRepository) {
      _loadSavedMock();
    }
  }

  Future<void> _loadSavedMock() async {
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

  /// Restores an existing Supabase session on cold start and resolves the
  /// corresponding retailer approval status from `public.retailers`.
  Future<void> restoreSession() async {
    final client = _supabase;
    if (client == null) return;

    final session = client.auth.currentSession;
    if (session == null) {
      _unsubscribeRetailerRealtime();
      state = const AuthState(
        status: AuthStatus.unauthenticated,
        profile: null,
        isLoading: false,
        isFirstLaunch: false,
      );
      return;
    }

    try {
      final profile = await _fetchCurrentRetailer(
        userId: session.user.id,
        phoneE164: session.user.phone,
      );
      if (profile == null) {
        state = state.copyWith(
          status: AuthStatus.profileIncomplete,
          clearProfile: true,
          verifiedPhoneE164: session.user.phone ?? state.verifiedPhoneE164,
          isLoading: false,
          clearError: true,
        );
      } else {
        state = state.copyWith(
          status: _mapApprovalStatus(profile.approvalStatus),
          profile: profile,
          verifiedPhoneE164: session.user.phone ?? profile.phone,
          isLoading: false,
          clearError: true,
        );
      }
      _subscribeRetailerRealtime(session.user.id);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to verify your account status. Please retry.',
      );
    }
  }

  /// Re-queries `public.retailers` for the signed-in user so approval or
  /// suspension updates made by an admin take effect immediately.
  Future<void> refreshProfileStatus() async {
    final client = _supabase;
    if (client == null) return;
    final user = client.auth.currentUser;
    if (user == null) {
      state = const AuthState(
        status: AuthStatus.unauthenticated,
        profile: null,
        isLoading: false,
      );
      return;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final profile = await _fetchCurrentRetailer(
        userId: user.id,
        phoneE164: user.phone,
      );
      if (profile == null) {
        state = state.copyWith(
          status: AuthStatus.profileIncomplete,
          clearProfile: true,
          verifiedPhoneE164: user.phone ?? state.verifiedPhoneE164,
          isLoading: false,
        );
      } else {
        state = state.copyWith(
          status: _mapApprovalStatus(profile.approvalStatus),
          profile: profile,
          verifiedPhoneE164: user.phone ?? profile.phone,
          isLoading: false,
        );
      }
      _subscribeRetailerRealtime(user.id);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Could not refresh status. Please try again.',
      );
    }
  }

  Future<RetailerProfileEntity?> _fetchCurrentRetailer({
    required String userId,
    String? phoneE164,
  }) async {
    final repo = _repo;
    if (repo is SupabaseAuthRepository) {
      return repo.findCurrentRetailer(userId: userId, phoneE164: phoneE164);
    }
    if (phoneE164 != null && phoneE164.isNotEmpty) {
      return repo.findRetailerByPhone(phoneE164);
    }
    return null;
  }

  void _subscribeRetailerRealtime(String userId) {
    final client = _supabase;
    if (client == null) return;
    if (_subscribedUserId == userId && _retailerChannel != null) return;

    _unsubscribeRetailerRealtime();
    _subscribedUserId = userId;

    final channel = client.channel('retailer-status-$userId');
    channel.onPostgresChanges(
      event: sb.PostgresChangeEvent.all,
      schema: 'public',
      table: 'retailers',
      filter: sb.PostgresChangeFilter(
        type: sb.PostgresChangeFilterType.eq,
        column: 'user_id',
        value: userId,
      ),
      callback: (payload) {
        if (payload.eventType == sb.PostgresChangeEvent.delete) {
          state = state.copyWith(
            status: AuthStatus.profileIncomplete,
            clearProfile: true,
            isLoading: false,
          );
          return;
        }
        final record = payload.newRecord;
        if (record.isNotEmpty) {
          final updated = SupabaseAuthRepository.mapRetailerRow(record);
          state = state.copyWith(
            status: _mapApprovalStatus(updated.approvalStatus),
            profile: updated,
            isLoading: false,
            clearError: true,
          );
        }
      },
    );
    channel.subscribe();
    _retailerChannel = channel;
  }

  void _unsubscribeRetailerRealtime() {
    final channel = _retailerChannel;
    if (channel != null && _supabase != null) {
      _supabase.removeChannel(channel);
    }
    _retailerChannel = null;
    _subscribedUserId = null;
  }

  static AuthStatus _mapApprovalStatus(RetailerApprovalStatus approvalStatus) {
    switch (approvalStatus) {
      case RetailerApprovalStatus.approved:
      case RetailerApprovalStatus.waitingApproval:
        return AuthStatus.approved;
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

  /// Step 1: Request OTP for a validated phone number.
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
    } on sb.AuthException catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message.isNotEmpty
            ? e.message
            : 'Unable to send verification code. Please try again.',
      );
      return false;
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
    } on sb.AuthException catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message.isNotEmpty
            ? e.message
            : 'Failed to resend OTP. Please try again.',
      );
      return false;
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
      final uid = _supabase?.auth.currentUser?.id;
      if (uid != null) {
        _subscribeRetailerRealtime(uid);
      }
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
    final uid = _supabase?.auth.currentUser?.id;
    if (uid != null) {
      _subscribeRetailerRealtime(uid);
    } else {
      await MockStorageService.saveActiveRetailerId(existing.id);
    }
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

  /// Test-only helper used by existing mock unit/widget tests.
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

  /// Register new retailer profile (immediately active).
  Future<bool> registerRetailer({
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

    try {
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

      final resolvedStatus = _mapApprovalStatus(newProfile.approvalStatus);
      state = state.copyWith(
        status: resolvedStatus,
        profile: newProfile,
        isLoading: false,
        clearError: true,
      );
      final uid = _supabase?.auth.currentUser?.id;
      if (uid != null) {
        _subscribeRetailerRealtime(uid);
      } else {
        await MockStorageService.saveActiveRetailerId(newProfile.id);
      }
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to submit registration. Please try again.',
      );
      return false;
    }
  }

  /// Update optional FSSAI license number (null/empty allowed).
  Future<bool> updateFssaiNumber(String? fssaiNumber) async {
    final current = state.profile;
    if (current == null) return false;
    try {
      final updated = await _repo.updateFssaiNumber(
        retailerId: current.id,
        fssaiNumber: fssaiNumber,
      );
      state = state.copyWith(profile: updated, clearError: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> signOut() async {
    _unsubscribeRetailerRealtime();
    final client = _supabase;
    if (client != null) {
      await FcmService.instance.deactivateCurrentDeviceToken(
        SupabaseNotificationRepository(client),
      );
    }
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

  @override
  void dispose() {
    _authSubscription?.cancel();
    _unsubscribeRetailerRealtime();
    super.dispose();
  }
}

final authControllerProvider = StateNotifierProvider<AuthNotifier, AuthState>((
  ref,
) {
  final repo = ref.watch(authRepositoryProvider);
  return AuthNotifier(repo);
});
