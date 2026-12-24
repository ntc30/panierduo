import 'dart:js_interop';

import 'package:web/web.dart' as web;

class HttpText {
  HttpText._();

  static Future<String?> get(String url) async {
    try {
      final resp = await web.window.fetch(url.toJS).toDart;
      if (!resp.ok) return null;
      return (await resp.text().toDart).toDart;
    } catch (_) {
      return null;
    }
  }
}
