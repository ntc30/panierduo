import 'system_notifications_stub.dart'
    if (dart.library.js_interop) 'system_notifications_web.dart'
    if (dart.library.io) 'system_notifications_io.dart' as impl;

enum NotificationPermissionStatus { granted, denied, prompt, unsupported }

class SystemNotifications {
  SystemNotifications._();

  static NotificationPermissionStatus get permission => impl.getPermission();

  static Future<NotificationPermissionStatus> requestPermission() =>
      impl.requestPermission();

  static Future<void> show({
    required String title,
    String? body,
  }) =>
      impl.showNotification(title: title, body: body);
}
