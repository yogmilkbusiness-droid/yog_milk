import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'supabase_notification_repository.dart';

const String kYogMilkNotificationChannelId = 'yog_milk_notifications';
const String kYogMilkNotificationChannelName = 'Yog Milk Alerts';
const String kYogMilkNotificationChannelDesc =
    'Order updates, dawn delivery tracking, payments, and dairy supply alerts.';

/// Top-level background handler required by firebase_messaging.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {
    // Gracefully ignore if Firebase is unavailable in background isolate.
  }
}

/// Manages Firebase initialization, Android 13+ notification permissions,
/// `yog_milk_notifications` channel, FCM token registration/deactivation,
/// and foreground/background/terminated tap navigation.
class FcmService {
  FcmService._();
  static final FcmService instance = FcmService._();

  static const String _prefPermissionPrompted = 'fcm_permission_prompted';

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _firebaseAvailable = false;
  Future<void>? _initFuture;
  String? _currentToken;
  String? _pendingRoute;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onMessageOpenedSub;

  void Function(String route)? _onNavigate;
  void Function()? _onForegroundMessage;
  SupabaseNotificationRepository? _repo;

  String? consumePendingRoute() {
    final route = _pendingRoute;
    _pendingRoute = null;
    return route;
  }

  void attachHandlers({
    SupabaseNotificationRepository? repo,
    void Function(String route)? onNavigate,
    void Function()? onForegroundMessage,
  }) {
    _repo = repo;
    _onNavigate = onNavigate;
    _onForegroundMessage = onForegroundMessage;
  }

  Future<void> initialize() {
    if (_initFuture != null) return _initFuture!;
    _initFuture = _doInitialize();
    return _initFuture!;
  }

  Future<void> _doInitialize() async {
    if (_initialized || kIsWeb) return;
    _initialized = true;

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _firebaseAvailable = true;
    } catch (_) {
      _firebaseAvailable = false;
      return;
    }

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _localNotifications.initialize(
      settings: const InitializationSettings(android: androidInit),
      onDidReceiveNotificationResponse: (details) {
        final route = details.payload?.trim() ?? '';
        if (route.isNotEmpty) {
          _handleTapRoute(route);
        }
      },
    );

    const channel = AndroidNotificationChannel(
      kYogMilkNotificationChannelId,
      kYogMilkNotificationChannelName,
      description: kYogMilkNotificationChannelDesc,
      importance: Importance.high,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    _onMessageSub = FirebaseMessaging.onMessage.listen((message) {
      _showForegroundBanner(message);
      _onForegroundMessage?.call();
    });

    _onMessageOpenedSub =
        FirebaseMessaging.onMessageOpenedApp.listen((message) {
      final route = resolveRouteFromPayload(message.data);
      _handleTapRoute(route);
    });

    final initialMsg = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMsg != null) {
      _pendingRoute = resolveRouteFromPayload(initialMsg.data);
    }

    _tokenRefreshSub =
        FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
      _currentToken = newToken;
      _repo?.registerDeviceToken(newToken).catchError((_) {});
    });
  }

  /// Requests Android 13+ notification permission once (does not nag if denied)
  /// and registers the device token for the authenticated user.
  Future<void> syncTokenForAuthenticatedUser(
    SupabaseNotificationRepository repo,
  ) async {
    _repo = repo;
    await (_initFuture ?? initialize());
    if (!_firebaseAvailable) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final alreadyPrompted = prefs.getBool(_prefPermissionPrompted) ?? false;
      final messaging = FirebaseMessaging.instance;

      final currentSettings = await messaging.getNotificationSettings();
      if (currentSettings.authorizationStatus ==
              AuthorizationStatus.notDetermined &&
          !alreadyPrompted) {
        await prefs.setBool(_prefPermissionPrompted, true);
        await messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
      }

      final token = await messaging.getToken();
      if (token != null && token.trim().isNotEmpty) {
        _currentToken = token.trim();
        await repo.registerDeviceToken(_currentToken!);
      }
    } catch (_) {
      // Never block app login if FCM token registration fails transiently.
    }
  }

  /// Deactivates ONLY this device's FCM token on logout / account switch.
  Future<void> deactivateCurrentDeviceToken(
    SupabaseNotificationRepository? repo,
  ) async {
    final token = _currentToken;
    if (token == null || token.isEmpty || repo == null) return;
    try {
      await repo.deactivateDeviceToken(token);
    } catch (_) {
      // Ignore network failure during logout cleanup.
    }
  }

  void _showForegroundBanner(RemoteMessage message) {
    final title = message.notification?.title ?? 'YOG MILK';
    final body = message.notification?.body ?? '';
    if (body.isEmpty && message.notification == null) return;

    final route = resolveRouteFromPayload(message.data);
    _localNotifications.show(
      id: message.hashCode,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          kYogMilkNotificationChannelId,
          kYogMilkNotificationChannelName,
          channelDescription: kYogMilkNotificationChannelDesc,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: route,
    );
  }

  void _handleTapRoute(String route) {
    if (_onNavigate != null) {
      _onNavigate!(route);
    } else {
      _pendingRoute = route;
    }
  }

  static String resolveRouteFromPayload(Map<String, dynamic> data) {
    final rawRoute = (data['action_route'] as String?)?.trim() ?? '';
    if (rawRoute.startsWith('/orders/') ||
        rawRoute.startsWith('/invoices/') ||
        rawRoute == '/orders' ||
        rawRoute == '/invoices' ||
        rawRoute == '/payments' ||
        rawRoute == '/notifications') {
      return rawRoute;
    }
    final refId = (data['reference_id'] as String?)?.trim() ?? '';
    final category = ((data['category'] as String?) ?? '').toUpperCase();
    if (refId.isNotEmpty) {
      if (refId.toUpperCase().startsWith('INV-')) return '/invoices/$refId';
      if (category == 'DELIVERIES') return '/orders/$refId/tracking';
      if (category == 'ORDERS' || category == 'PAYMENTS') {
        return '/orders/$refId';
      }
    }
    return '/notifications';
  }

  Future<void> dispose() async {
    await _tokenRefreshSub?.cancel();
    await _onMessageSub?.cancel();
    await _onMessageOpenedSub?.cancel();
  }
}
