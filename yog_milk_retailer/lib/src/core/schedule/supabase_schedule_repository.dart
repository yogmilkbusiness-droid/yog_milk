import 'package:supabase_flutter/supabase_flutter.dart';
import '../mock_engine/contracts/schedule_repository.dart';

/// Immutable snapshot returned by [SupabaseScheduleRepository.fetchLiveSchedule].
class LiveScheduleSnapshot {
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

  const LiveScheduleSnapshot({
    required this.isWindowOpen,
    required this.opensAt,
    required this.closesAt,
    required this.closesAtDisplay,
    required this.nextOpenDisplay,
    required this.nextDawnDispatchSlot,
    required this.operationalDays,
    this.closureReason,
    this.exceptionName,
    this.isExceptionClosure = false,
  });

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

/// Live Supabase repository for ordering schedule evaluation & weekly display.
///
/// Always treats `public.is_ordering_window_open()` as the authoritative gate
/// and fails closed (`isWindowOpen = false`) on any retrieval or RPC error.
class SupabaseScheduleRepository implements ScheduleRepository {
  SupabaseScheduleRepository(this._client);

  final SupabaseClient _client;

  Future<LiveScheduleSnapshot> fetchLiveSchedule({DateTime? nowUtc}) async {
    final istNow = toIstDateTime(nowUtc ?? DateTime.now().toUtc());
    final todayIstStr = formatIstDate(istNow);

    final results = await Future.wait<dynamic>([
      _client.rpc('is_ordering_window_open'),
      _client.from('ordering_schedules').select().limit(1).maybeSingle(),
      _client
          .from('ordering_schedule_exceptions')
          .select('exception_date, name, reason, closure_type')
          .gte('exception_date', todayIstStr)
          .order('exception_date', ascending: true)
          .limit(14),
    ]);

    final gateRaw = results[0];
    final scheduleRow = results[1] as Map<String, dynamic>?;
    final exceptionsRaw = (results[2] as List<dynamic>)
        .cast<Map<String, dynamic>>();

    return evaluateSchedule(
      gateRpcResult: gateRaw is Map<String, dynamic>
          ? gateRaw
          : (gateRaw is Map ? Map<String, dynamic>.from(gateRaw) : null),
      scheduleRow: scheduleRow,
      exceptionRows: exceptionsRaw,
      nowIst: istNow,
    );
  }

  @override
  Future<OrderingSchedule> getActiveSchedule() async {
    final snapshot = await fetchLiveSchedule();
    return snapshot.toEntity();
  }

  @override
  Stream<OrderingSchedule> watchSchedule() async* {
    yield await getActiveSchedule();
  }

  /// Converts a UTC (or local) [DateTime] to Asia/Kolkata (`UTC+05:30`).
  static DateTime toIstDateTime(DateTime dt) {
    return dt.toUtc().add(const Duration(hours: 5, minutes: 30));
  }

  static String formatIstDate(DateTime ist) {
    final y = ist.year.toString().padLeft(4, '0');
    final m = ist.month.toString().padLeft(2, '0');
    final d = ist.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Pure deterministic evaluator combining the authoritative RPC result with
  /// saved `ordering_schedules` and `ordering_schedule_exceptions` in IST.
  static LiveScheduleSnapshot evaluateSchedule({
    required Map<String, dynamic>? gateRpcResult,
    required Map<String, dynamic>? scheduleRow,
    required List<Map<String, dynamic>> exceptionRows,
    required DateTime nowIst,
  }) {
    // Fail-closed if backend gate did not explicitly return is_open == true.
    final isOpen = gateRpcResult != null && gateRpcResult['is_open'] == true;
    final rpcReason = gateRpcResult?['reason'] as String?;
    final isException = gateRpcResult?['is_exception'] == true;
    final exceptionName = gateRpcResult?['exception_name'] as String?;

    if (scheduleRow == null) {
      return LiveScheduleSnapshot(
        isWindowOpen: false,
        opensAt: '07:00',
        closesAt: '17:00',
        closesAtDisplay: '05:00 PM',
        nextOpenDisplay: 'Schedule unavailable',
        nextDawnDispatchSlot: '05:00 AM - 08:00 AM',
        operationalDays: const [],
        closureReason: rpcReason ?? 'Ordering schedule is not configured.',
        exceptionName: exceptionName,
        isExceptionClosure: isException,
      );
    }

    final defaultOpen = _toHHMM(scheduleRow['open_time'] as String?, '07:00');
    final defaultClose = _toHHMM(scheduleRow['close_time'] as String?, '17:00');
    final nextDawnSlot =
        (scheduleRow['next_dawn_dispatch_slot'] as String?) ??
        '05:00 AM - 08:00 AM';

    final operatingDays =
        ((scheduleRow['operating_days'] as List<dynamic>?) ??
                const [1, 2, 3, 4, 5, 6])
            .map((e) => (e as num).toInt())
            .toSet();

    final weeklyRaw =
        (scheduleRow['weekly_days'] as List<dynamic>?) ?? const [];
    final weeklyByDow = <int, Map<String, dynamic>>{};
    for (final item in weeklyRaw) {
      if (item is Map) {
        final map = Map<String, dynamic>.from(item);
        final dow = _dayCodeToIsoDow((map['dayCode'] as String?) ?? '');
        if (dow != null) {
          weeklyByDow[dow] = map;
        }
      }
    }

    final todayDow = nowIst.weekday; // 1=Mon..7=Sun
    final todayCfg = _dayConfigForDow(
      dow: todayDow,
      weeklyByDow: weeklyByDow,
      operatingDays: operatingDays,
      defaultOpen: defaultOpen,
      defaultClose: defaultClose,
    );

    final exceptionDates = <String>{};
    for (final exc in exceptionRows) {
      final d = exc['exception_date'] as String?;
      if (d != null && d.isNotEmpty) {
        exceptionDates.add(d);
      }
    }

    final nextOpenDisplay = _computeNextOpenDisplay(
      nowIst: nowIst,
      isOpen: isOpen,
      weeklyByDow: weeklyByDow,
      operatingDays: operatingDays,
      exceptionDates: exceptionDates,
      defaultOpen: defaultOpen,
      defaultClose: defaultClose,
    );

    final operationalDays = <String>[];
    for (var dow = 1; dow <= 7; dow++) {
      final cfg = _dayConfigForDow(
        dow: dow,
        weeklyByDow: weeklyByDow,
        operatingDays: operatingDays,
        defaultOpen: defaultOpen,
        defaultClose: defaultClose,
      );
      if (cfg.enabled) {
        operationalDays.add(_isoDowName(dow));
      }
    }

    return LiveScheduleSnapshot(
      isWindowOpen: isOpen,
      opensAt: todayCfg.openTime,
      closesAt: todayCfg.closeTime,
      closesAtDisplay: _format12Hour(todayCfg.closeTime),
      nextOpenDisplay: nextOpenDisplay,
      nextDawnDispatchSlot: nextDawnSlot,
      operationalDays: operationalDays,
      closureReason: isOpen ? null : rpcReason,
      exceptionName: exceptionName,
      isExceptionClosure: isException,
    );
  }

  static _DayCfg _dayConfigForDow({
    required int dow,
    required Map<int, Map<String, dynamic>> weeklyByDow,
    required Set<int> operatingDays,
    required String defaultOpen,
    required String defaultClose,
  }) {
    final entry = weeklyByDow[dow];
    if (entry != null) {
      return _DayCfg(
        enabled: entry['enabled'] == true,
        openTime: _toHHMM(entry['openTime'] as String?, defaultOpen),
        closeTime: _toHHMM(entry['closeTime'] as String?, defaultClose),
      );
    }
    return _DayCfg(
      enabled: operatingDays.contains(dow),
      openTime: defaultOpen,
      closeTime: defaultClose,
    );
  }

  static String _computeNextOpenDisplay({
    required DateTime nowIst,
    required bool isOpen,
    required Map<int, Map<String, dynamic>> weeklyByDow,
    required Set<int> operatingDays,
    required Set<String> exceptionDates,
    required String defaultOpen,
    required String defaultClose,
  }) {
    if (isOpen) {
      final todayCfg = _dayConfigForDow(
        dow: nowIst.weekday,
        weeklyByDow: weeklyByDow,
        operatingDays: operatingDays,
        defaultOpen: defaultOpen,
        defaultClose: defaultClose,
      );
      return 'Open until ${_format12Hour(todayCfg.closeTime)} IST';
    }

    final currentMinutes = nowIst.hour * 60 + nowIst.minute;

    for (var offset = 0; offset <= 7; offset++) {
      final candidate = nowIst.add(Duration(days: offset));
      final dateStr = formatIstDate(candidate);
      if (exceptionDates.contains(dateStr)) continue;

      final cfg = _dayConfigForDow(
        dow: candidate.weekday,
        weeklyByDow: weeklyByDow,
        operatingDays: operatingDays,
        defaultOpen: defaultOpen,
        defaultClose: defaultClose,
      );
      if (!cfg.enabled) continue;

      final openMinutes = _toMinutes(cfg.openTime);
      if (offset == 0 && currentMinutes >= openMinutes) {
        continue;
      }

      final open12 = '${_format12Hour(cfg.openTime)} IST';
      if (offset == 0) return 'Today at $open12';
      if (offset == 1) return 'Tomorrow at $open12';
      return '${_isoDowName(candidate.weekday)} at $open12';
    }

    return 'Check back soon';
  }

  static String _toHHMM(String? raw, String fallback) {
    if (raw == null || raw.isEmpty) return fallback;
    final match = RegExp(r'^(\d{2}:\d{2})').firstMatch(raw.trim());
    return match != null ? match.group(1)! : fallback;
  }

  static int _toMinutes(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return 0;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    return h * 60 + m;
  }

  static String _format12Hour(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return hhmm;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    final period = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '${h12.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')} $period';
  }

  static int? _dayCodeToIsoDow(String code) {
    switch (code.toUpperCase()) {
      case 'MON':
        return 1;
      case 'TUE':
        return 2;
      case 'WED':
        return 3;
      case 'THU':
        return 4;
      case 'FRI':
        return 5;
      case 'SAT':
        return 6;
      case 'SUN':
        return 7;
      default:
        return null;
    }
  }

  static String _isoDowName(int dow) {
    const names = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    return names[(dow - 1).clamp(0, 6)];
  }
}

class _DayCfg {
  final bool enabled;
  final String openTime;
  final String closeTime;

  const _DayCfg({
    required this.enabled,
    required this.openTime,
    required this.closeTime,
  });
}
