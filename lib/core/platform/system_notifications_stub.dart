import 'system_notifications.dart';

NotificationPermissionStatus getPermission() =>
    NotificationPermissionStatus.unsupported;

Future<NotificationPermissionStatus> requestPermission() async =>
    NotificationPermissionStatus.unsupported;

Future<void> showNotification({
  required String title,
  String? body,
}) async {}
