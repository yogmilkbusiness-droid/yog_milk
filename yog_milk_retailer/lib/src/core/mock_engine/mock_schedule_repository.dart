import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../schedule/supabase_schedule_repository.dart';
import '../supabase/supabase_config.dart';
import 'auth_controller.dart';
import 'contracts/schedule_repository.dart';

class ScheduleState {
  final bool isWindowOpen;
  final String opensAt;
  final String closesAt;
  final String closesAtDisplay;
  final String nextOpenDisplay;
  final String nextDawnDispatchSlot;
  final List<String> operationalDays;
  final String? closureReason;
  final String? exceptionName;
  final bool isExceptionClosure;
  final bool isLoading;
  final String? errorMessage;
  final bool isLiveBacked;

  const ScheduleState({
    required this.isWindowOpen,
    this.opensAt = '07:00',
    this.closesAt = '17:00',
    this.closesAtDisplay = '05:00 PM',
    this.nextOpenDisplay = 'Tomorrow at 07:00 AM',
    this.nextDawnDispatchSlot = '05:00 AM - 08:00 AM',
    this.operationalDays = const [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ],
    this.closureReason,
    this.exceptionName,
    this.isExceptionClosure = false,
    this.isLoading = false,
    this.errorMessage,
    this.isLiveBacked = false,
  });

  ScheduleState copyWith({
    bool? isWindowOpen,
    String? opensAt,
    String? closesAt,
    String? closesAtDisplay,
    String? nextOpenDisplay,
    String? nextDawnDispatchSlot,
    List<String>? operationalDays,
    String? closureReason,
    bool clearClosureReason = false,
    String? exceptionName,
    bool clearExceptionName = false,
    bool? isExceptionClosure,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    bool? isLiveBacked,
  }) {
    return ScheduleState(
      isWindowOpen: isWindowOpen ?? this.isWindowOpen,
      opensAt: opensAt ?? this.opensAt,
      closesAt: closesAt ?? this.closesAt,
      closesAtDisplay: closesAtDisplay ?? this.closesAtDisplay,
      nextOpenDisplay: nextOpenDisplay ?? this.nextOpenDisplay,
      nextDawnDispatchSlot: nextDawnDispatchSlot ?? this.nextDawnDispatchSlot,
      operationalDays: operationalDays ?? this.operationalDays,
      closureReason: clearClosureReason
          ? null
          : (closureReason ?? this.closureReason),
      exceptionName: clearExceptionName
          ? null
          : (exceptionName ?? this.exceptionName),
      isExceptionClosure: isExceptionClosure ?? this.isExceptionClosure,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isLiveBacked: isLiveBacked ?? this.isLiveBacked,
    );
  }

  OrderingSchedule toEntity() {
    return OrderingSchedule(
      isWindowOpen: isWindowOpen,
      opensAt: opensAt,
      closesAt: closesAt,
      nextOpenDisplay: nextOpenDisplay,
      closesAtDisplay: closesAtDisplay,
      operationalDays: operationalDays,
    );
  }
}

final scheduleRepositoryProvider = Provider<SupabaseScheduleRepository?>((ref) {
  final client = SupabaseBootstrap.clientOrNull;
  if (client != null) {
    return SupabaseScheduleRepository(client);
  }
  return null;
});

class ScheduleNotifier extends StateNotifier<ScheduleState> {
  final SupabaseScheduleRepository? _repo;

  ScheduleNotifier([this._repo, bool shouldLoadImmediately = false])
    : super(
        _repo != null
            // Fail-closed until backend is_ordering_window_open() responds.
            ? const ScheduleState(
                isWindowOpen: false,
                isLoading: true,
                isLiveBacked: true,
              )
            : const ScheduleState(
                isWindowOpen: true,
                isLoading: false,
                isLiveBacked: false,
              ),
      ) {
    if (_repo != null && shouldLoadImmediately) {
      refreshSchedule();
    } else if (_repo != null) {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> refreshSchedule() async {
    final repo = _repo;
    if (repo == null) return;

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final snapshot = await repo.fetchLiveSchedule();
      state = state.copyWith(
        isWindowOpen: snapshot.isWindowOpen,
        opensAt: snapshot.opensAt,
        closesAt: snapshot.closesAt,
        closesAtDisplay: snapshot.closesAtDisplay,
        nextOpenDisplay: snapshot.nextOpenDisplay,
        nextDawnDispatchSlot: snapshot.nextDawnDispatchSlot,
        operationalDays: snapshot.operationalDays,
        closureReason: snapshot.closureReason,
        clearClosureReason: snapshot.closureReason == null,
        exceptionName: snapshot.exceptionName,
        clearExceptionName: snapshot.exceptionName == null,
        isExceptionClosure: snapshot.isExceptionClosure,
        isLoading: false,
        clearError: true,
      );
    } catch (_) {
      // Fail closed: never assume ordering is open when validation fails.
      state = state.copyWith(
        isWindowOpen: false,
        isLoading: false,
        errorMessage: 'Unable to verify ordering window. Ordering paused.',
      );
    }
  }

  /// Mock-only toggle; ignored when backed by live Supabase schedule.
  void toggleWindow(bool isOpen) {
    if (state.isLiveBacked) return;
    state = state.copyWith(isWindowOpen: isOpen);
  }
}

final scheduleProvider = StateNotifierProvider<ScheduleNotifier, ScheduleState>(
  (ref) {
    final repo = ref.watch(scheduleRepositoryProvider);
    final auth = ref.watch(authControllerProvider);
    return ScheduleNotifier(repo, auth.isAuthenticated);
  },
);
