library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../localization/locale_controller.dart';
import '../notifications/supabase_notification_repository.dart';
import '../supabase/supabase_config.dart';
import 'contracts/notification_repository.dart';
import 'seed/mock_notifications.dart';

class NotificationsMetaState {
  final bool isLiveBacked;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final String? errorMessage;
  final bool isAuthError;
  final NotificationCategory selectedCategory;
  final int currentPage;

  const NotificationsMetaState({
    required this.isLiveBacked,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.errorMessage,
    this.isAuthError = false,
    this.selectedCategory = NotificationCategory.all,
    this.currentPage = 1,
  });

  NotificationsMetaState copyWith({
    bool? isLiveBacked,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    String? errorMessage,
    bool clearError = false,
    bool? isAuthError,
    NotificationCategory? selectedCategory,
    int? currentPage,
  }) {
    return NotificationsMetaState(
      isLiveBacked: isLiveBacked ?? this.isLiveBacked,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isAuthError: clearError ? false : (isAuthError ?? this.isAuthError),
      selectedCategory: selectedCategory ?? this.selectedCategory,
      currentPage: currentPage ?? this.currentPage,
    );
  }
}

class NotificationsMetaNotifier extends StateNotifier<NotificationsMetaState> {
  NotificationsMetaNotifier()
      : super(
          NotificationsMetaState(isLiveBacked: SupabaseBootstrap.isInitialized),
        );

  void update(NotificationsMetaState Function(NotificationsMetaState) fn) {
    state = fn(state);
  }
}

final notificationMetaProvider =
    StateNotifierProvider<NotificationsMetaNotifier, NotificationsMetaState>(
        (ref) {
  return NotificationsMetaNotifier();
});

final notificationRepositoryProvider =
    Provider<SupabaseNotificationRepository?>((ref) {
  final client = SupabaseBootstrap.clientOrNull;
  if (client == null) return null;
  return SupabaseNotificationRepository(client);
});

/// StateNotifier for notifications feed and read/unread interactions.
class NotificationNotifier extends StateNotifier<List<NotificationEntity>> {
  NotificationNotifier(this._repo, this._metaNotifier, this._languageCode)
      : super(
          _repo == null
              ? List<NotificationEntity>.from(mockInitialNotificationsList)
              : const [],
        ) {
    if (_repo != null) {
      _subscribeRealtime();
      loadNotifications();
    }
  }

  final SupabaseNotificationRepository? _repo;
  final NotificationsMetaNotifier _metaNotifier;
  final String _languageCode;
  RealtimeChannel? _channel;
  static const int _pageSize = 30;

  void _subscribeRealtime() {
    final repo = _repo;
    final uid = SupabaseBootstrap.clientOrNull?.auth.currentUser?.id;
    if (repo == null || uid == null) return;
    _channel = repo.subscribeToNotifications(
      userId: uid,
      onChanged: () => refresh(),
    );
  }

  @override
  void dispose() {
    final ch = _channel;
    final client = SupabaseBootstrap.clientOrNull;
    if (ch != null && client != null) {
      client.removeChannel(ch);
    }
    super.dispose();
  }

  Future<void> loadNotifications({
    NotificationCategory? category,
    bool reset = true,
  }) async {
    final repo = _repo;
    if (repo == null) return;

    final nextCat = category ?? _metaNotifier.state.selectedCategory;
    final nextPage = reset ? 1 : _metaNotifier.state.currentPage + 1;

    _metaNotifier.update(
      (s) => s.copyWith(
        isLoading: reset,
        isLoadingMore: !reset,
        clearError: true,
        selectedCategory: nextCat,
        currentPage: nextPage,
      ),
    );

    try {
      final res = await repo.getNotificationsPage(
        languageCode: _languageCode,
        category: nextCat,
        page: nextPage,
        pageSize: _pageSize,
      );
      if (!mounted) return;
      state = reset ? res.notifications : [...state, ...res.notifications];
      _metaNotifier.update(
        (s) => s.copyWith(
          isLoading: false,
          isLoadingMore: false,
          hasMore: res.hasMore,
        ),
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      _metaNotifier.update(
        (s) => s.copyWith(
          isLoading: false,
          isLoadingMore: false,
          isAuthError: true,
          errorMessage: e.message,
        ),
      );
    } on PostgrestException catch (e) {
      if (!mounted) return;
      final isAuth = e.code == '42501' || e.code == 'PGRST301';
      _metaNotifier.update(
        (s) => s.copyWith(
          isLoading: false,
          isLoadingMore: false,
          isAuthError: isAuth,
          errorMessage: e.message,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _metaNotifier.update(
        (s) => s.copyWith(
          isLoading: false,
          isLoadingMore: false,
          errorMessage: e.toString(),
        ),
      );
    }
  }

  Future<void> refresh() => loadNotifications(reset: true);

  Future<void> loadMore() {
    if (_metaNotifier.state.isLoadingMore || !_metaNotifier.state.hasMore) {
      return Future.value();
    }
    return loadNotifications(reset: false);
  }

  /// Marks a specific notification as read.
  Future<void> markAsRead(String id) async {
    state = [
      for (final n in state)
        if (n.id == id) n.copyWith(isRead: true) else n,
    ];
    if (_repo != null) {
      try {
        await _repo.markAsRead(id);
      } catch (_) {}
    }
  }

  /// Marks a specific notification as unread.
  Future<void> markAsUnread(String id) async {
    state = [
      for (final n in state)
        if (n.id == id) n.copyWith(isRead: false) else n,
    ];
    if (_repo != null) {
      try {
        await _repo.markAsUnread(id);
      } catch (_) {}
    }
  }

  /// Marks all notifications as read.
  Future<void> markAllAsRead() async {
    state = [
      for (final n in state) n.copyWith(isRead: true),
    ];
    if (_repo != null) {
      try {
        await _repo.markAllAsRead();
      } catch (_) {}
    }
  }

  /// Adds a new notification to top of feed (mock/offline test helper).
  void addNotification({
    required String title,
    required String body,
    required NotificationCategory category,
    String? relatedOrderCode,
    String? relatedInvoiceNumber,
    String? actionRoute,
    String? actionLabel,
  }) {
    final newNotif = NotificationEntity(
      id: 'notif-${100 + state.length + 1}',
      title: title,
      body: body,
      timestamp: DateTime.now(),
      category: category,
      isRead: false,
      relatedOrderCode: relatedOrderCode,
      relatedInvoiceNumber: relatedInvoiceNumber,
      actionRoute: actionRoute,
      actionLabel: actionLabel,
    );

    state = [newNotif, ...state];
  }

  /// Number of unread notifications.
  int get unreadCount => state.where((n) => !n.isRead).length;

  /// Retrieves a notification by its id.
  NotificationEntity? getNotificationById(String id) {
    try {
      return state.firstWhere((n) => n.id == id);
    } catch (_) {
      return null;
    }
  }
}

/// Global provider for notifications.
final notificationsProvider =
    StateNotifierProvider<NotificationNotifier, List<NotificationEntity>>(
        (ref) {
  final repo = ref.watch(notificationRepositoryProvider);
  final meta = ref.read(notificationMetaProvider.notifier);
  final locale = ref.watch(localeControllerProvider);
  return NotificationNotifier(repo, meta, locale.languageCode);
});
