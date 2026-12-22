import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'system_notifications.dart';

@JS('Notification.permission')
external String? get _jsNotificationPermission;

@JS('window.__requestSystemNotifPermission')
external JSPromise<JSString> _requestPermJs();

@JS('window.__showSystemNotification')
external JSBoolean _showNotifJs(JSString title, JSString body);

NotificationPermissionStatus getPermission() {
  try {
    final perm = _jsNotificationPermission;
    switch (perm) {
      case 'granted':
        return NotificationPermissionStatus.granted;
      case 'denied':
        return NotificationPermissionStatus.denied;
      case 'default':
        return NotificationPermissionStatus.prompt;
      default:
        return NotificationPermissionStatus.unsupported;
    }
  } catch (_) {
    return NotificationPermissionStatus.unsupported;
  }
}

Future<NotificationPermissionStatus> requestPermission() async {
  try {
    final result = (await _requestPermJs().toDart).toDart;
    switch (result) {
      case 'granted':
        return NotificationPermissionStatus.granted;
      case 'denied':
        return NotificationPermissionStatus.denied;
      default:
        return NotificationPermissionStatus.prompt;
    }
  } catch (_) {
    return NotificationPermissionStatus.unsupported;
  }
}

Future<void> showNotification({
  required String title,
  String? body,
}) async {
  try {
    if (getPermission() != NotificationPermissionStatus.granted) return;
    _showNotifJs(title.toJS, (body ?? '').toJS);
  } catch (_) {
    // Fallback silencieux si le navigateur restreint Notification() en PWA.
    try {
      web.Notification(
        title,
        web.NotificationOptions(body: body ?? '', icon: 'icons/Icon-192.png?v=2'),
      );
    } catch (_) {}
  }
}
