import 'dart:js_interop';

import 'package:web/web.dart' as web;

Future<bool> shareText({
  required String title,
  required String text,
  String? url,
}) async {
  try {
    final data = (url != null && url.isNotEmpty)
        ? web.ShareData(title: title, text: text, url: url)
        : web.ShareData(title: title, text: text);
    await web.window.navigator.share(data).toDart;
    return true;
  } catch (e) {
    final msg = e.toString().toLowerCase();
    // Annulation volontaire de l'utilisateur dans le menu de partage : ne pas fallback.
    if (msg.contains('abort')) return true;
    return false;
  }
}
