import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Environment configuration supplied at build/run time via `--dart-define`
/// or `--dart-define-from-file=dart_defines.json`.
class SupabaseConfig {
  const SupabaseConfig._();

  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;
}

/// Safe bootstrapper for Supabase client initialization.
class SupabaseBootstrap {
  const SupabaseBootstrap._();

  static bool _initialized = false;
  static String? _lastError;

  static bool get isInitialized {
    if (_initialized) return true;
    try {
      // Check if Supabase singleton was already initialized externally.
      Supabase.instance.client;
      _initialized = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  static String? get lastError => _lastError;

  /// Returns `Supabase.instance.client` if initialized, otherwise `null`.
  static SupabaseClient? get clientOrNull {
    if (!isInitialized) return null;
    return Supabase.instance.client;
  }

  /// Initializes Supabase once using `--dart-define` values.
  /// Returns `true` when initialization succeeded or was already completed.
  static Future<bool> initialize() async {
    if (isInitialized) return true;

    if (!SupabaseConfig.isConfigured) {
      _lastError =
          'Missing SUPABASE_URL or SUPABASE_ANON_KEY. Pass --dart-define-from-file=dart_defines.json or --dart-define flags.';
      if (kReleaseMode) {
        throw StateError(_lastError!);
      }
      if (kDebugMode) {
        debugPrint('[SupabaseBootstrap] $_lastError');
      }
      return false;
    }

    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        anonKey: SupabaseConfig.anonKey,
        authOptions: const FlutterAuthClientOptions(
          authFlowType: AuthFlowType.pkce,
        ),
      );
      _initialized = true;
      _lastError = null;
      return true;
    } catch (e) {
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('[SupabaseBootstrap] Initialization failed: $e');
      }
      return false;
    }
  }
}
