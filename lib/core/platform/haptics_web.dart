import 'dart:js_interop';

import 'package:web/web.dart' as web;

Future<void> hapticLight() async {
  try {
    web.window.navigator.vibrate(12.toJS);
  } catch (_) {}
}

Future<void> hapticMedium() async {
  try {
    web.window.navigator.vibrate(24.toJS);
  } catch (_) {}
}

Future<void> hapticSuccess() async {
  try {
    web.window.navigator.vibrate([18, 40, 28].map((e) => e.toJS).toList().toJS);
  } catch (_) {}
}
