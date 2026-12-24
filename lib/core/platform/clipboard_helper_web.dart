import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Copie dans le presse-papiers sur Web, avec fallback `execCommand('copy')`
/// pour les origines HTTP locales (ex. `http://192.168.x.x:8080` sur téléphone)
/// où `navigator.clipboard` est bloqué par le navigateur.
class ClipboardHelper {
  ClipboardHelper._();

  static Future<bool> copy(String text) async {
    // 1) Essaie d'abord l'API moderne (HTTPS / localhost)
    try {
      final nav = web.window.navigator;
      final isSecure = web.window.isSecureContext;
      if (isSecure) {
        await nav.clipboard.writeText(text).toDart;
        return true;
      }
    } catch (_) {}

    // 2) Fallback textarea + document.execCommand('copy') (fonctionne en HTTP LAN)
    try {
      final doc = web.document;
      final ta = doc.createElement('textarea') as web.HTMLTextAreaElement;
      ta.value = text;
      ta.readOnly = true;
      ta.style.position = 'fixed';
      ta.style.top = '-9999px';
      ta.style.left = '-9999px';
      ta.style.opacity = '0';
      doc.body?.appendChild(ta);
      ta.focus();
      ta.select();
      ta.setSelectionRange(0, text.length);
      final ok = doc.callMethod<JSBoolean>('execCommand'.toJS, 'copy'.toJS).toDart;
      ta.remove();
      return ok;
    } catch (_) {
      return false;
    }
  }
}
