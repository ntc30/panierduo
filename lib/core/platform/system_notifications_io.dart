import 'package:flutter/foundation.dart';

import 'system_notifications.dart';

NotificationPermissionStatus getPermission() =>
    NotificationPermissionStatus.prompt;

Future<NotificationPermissionStatus> requestPermission() async =>
    NotificationPermissionStatus.granted;

Future<void> showNotification({
  required String title,
  String? body,
}) async {
  // Les notifications système natives en arrière-plan seront activées avec FCM / plugin natif.
  debugPrint('Notification: $title ${body ?? ''}');
}
