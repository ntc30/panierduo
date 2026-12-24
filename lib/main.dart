import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/platform/invite_link_service.dart';
import 'core/platform/push_notification_service.dart';
import 'data/repositories/supabase_shopping_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await InviteLinkService.captureFromUrl();
  await SupabaseConfig.tryInitialize();
  await PushNotificationService.initialize();
  runApp(
    const ProviderScope(
      child: PanierDuoApp(),
    ),
  );
}
