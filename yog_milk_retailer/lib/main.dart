import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'src/core/localization/locale_controller.dart';
import 'src/core/mock_engine/persistence/mock_storage_service.dart';
import 'src/core/supabase/supabase_config.dart';

Future<void> _preloadAssetImage(String assetPath) {
  final completer = Completer<void>();
  final stream = AssetImage(assetPath).resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  listener = ImageStreamListener(
    (_, __) {
      stream.removeListener(listener);
      if (!completer.isCompleted) completer.complete();
    },
    onError: (_, __) {
      stream.removeListener(listener);
      if (!completer.isCompleted) completer.complete();
    },
  );
  stream.addListener(listener);
  return completer.future;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final startupWatch = Stopwatch()..start();
  await Future.wait([
    SupabaseBootstrap.initialize(),
    _preloadAssetImage('assets/images/yog_milk_logo_transparent.png'),
    _preloadAssetImage('assets/images/yog_milk_splash.jpg'),
  ]);
  final savedLocaleCode = await MockStorageService.getLocaleCode();
  final initialLocale =
      (savedLocaleCode != null && ['en', 'hi', 'mr'].contains(savedLocaleCode))
          ? Locale(savedLocaleCode)
          : const Locale('en');
  final remainingMs = 2000 - startupWatch.elapsedMilliseconds;
  if (remainingMs > 0) {
    await Future<void>.delayed(Duration(milliseconds: remainingMs));
  }
  runApp(
    ProviderScope(
      overrides: [
        localeControllerProvider.overrideWith(
          (_) => LocaleNotifier(initialLocale),
        ),
      ],
      child: const YogMilkRetailerApp(),
    ),
  );
}
