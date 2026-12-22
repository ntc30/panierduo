import 'dart:js_interop';

import 'package:web/web.dart' as web;

Future<bool> downloadIcsFile(String fileName, String content) async {
  try {
    final parts = [content.toJS].toJS;
    final blob = web.Blob(
      parts,
      web.BlobPropertyBag(type: 'text/calendar;charset=utf-8'),
    );
    final url = web.URL.createObjectURL(blob);
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = url
      ..download = fileName;
    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    web.URL.revokeObjectURL(url);
    return true;
  } catch (_) {
    return false;
  }
}
