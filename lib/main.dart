import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'data/repositories/supabase_shopping_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseConfig.tryInitialize();
  runApp(
    const ProviderScope(
      child: PanierDuoApp(),
    ),
  );
}
