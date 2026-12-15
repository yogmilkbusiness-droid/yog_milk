import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'src/core/supabase/supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final startupWatch = Stopwatch()..start();
  await SupabaseBootstrap.initialize();
  final remainingMs = 2000 - startupWatch.elapsedMilliseconds;
  if (remainingMs > 0) {
    await Future<void>.delayed(Duration(milliseconds: remainingMs));
  }
  runApp(const ProviderScope(child: YogMilkRetailerApp()));
}
