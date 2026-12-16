import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'src/core/constants/app_constants.dart';
import 'src/core/design_system/theme/app_theme.dart';
import 'src/core/localization/app_localizations.dart';
import 'src/core/localization/locale_controller.dart';
import 'src/core/mock_engine/auth_controller.dart';
import 'src/core/mock_engine/mock_schedule_repository.dart';
import 'src/core/mock_engine/notification_controller.dart';
import 'src/core/notifications/fcm_service.dart';
import 'src/core/router/app_router.dart';
import 'src/features/splash/splash_screen.dart';

/// Root application widget for Yog Milk Retailer Android App.
class YogMilkRetailerApp extends ConsumerStatefulWidget {
  const YogMilkRetailerApp({super.key});

  @override
  ConsumerState<YogMilkRetailerApp> createState() => _YogMilkRetailerAppState();
}

class _YogMilkRetailerAppState extends ConsumerState<YogMilkRetailerApp>
    with WidgetsBindingObserver {
  String? _lastFcmSyncedUserId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FcmService.instance.initialize();
    FcmService.instance.attachHandlers(
      repo: ref.read(notificationRepositoryProvider),
      onNavigate: (route) {
        if (!mounted) return;
        if (ref.read(authControllerProvider).isAuthenticated) {
          ref.read(appRouterProvider).push(route);
        }
      },
      onForegroundMessage: () {
        if (!mounted) return;
        ref.read(notificationsProvider.notifier).refresh();
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(authControllerProvider.notifier).refreshProfileStatus();
      if (ref.read(authControllerProvider).isAuthenticated) {
        ref.read(scheduleProvider.notifier).refreshSchedule();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final locale = ref.watch(localeControllerProvider);
    final authState = ref.watch(authControllerProvider);

    if (authState.isAuthenticated && authState.profile != null) {
      final uid = authState.profile!.id;
      if (_lastFcmSyncedUserId != uid) {
        _lastFcmSyncedUserId = uid;
        final repo = ref.read(notificationRepositoryProvider);
        if (repo != null) {
          FcmService.instance.syncTokenForAuthenticatedUser(repo);
        }
        final pendingRoute = FcmService.instance.consumePendingRoute();
        if (pendingRoute != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) router.push(pendingRoute);
          });
        }
      }
    } else if (!authState.isAuthenticated) {
      _lastFcmSyncedUserId = null;
    }

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: router,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        return SplashUncover(
          home: child ?? const SizedBox.shrink(),
          splash: const SplashScreen(),
        );
      },
    );
  }
}
