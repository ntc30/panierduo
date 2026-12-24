import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';

/// Dictée vocale Web native (`SpeechRecognition` / `webkitSpeechRecognition`) en `fr-FR`.
class VoiceDictation {
  VoiceDictation._();

  static JSObject? _recognition;

  static JSFunction? _getConstructor() {
    final w = globalContext;
    final std = w['SpeechRecognition'];
    if (std != null && !std.isUndefinedOrNull) {
      return std as JSFunction;
    }
    final webkit = w['webkitSpeechRecognition'];
    if (webkit != null && !webkit.isUndefinedOrNull) {
      return webkit as JSFunction;
    }
    return null;
  }

  static bool get isSupported => _getConstructor() != null;

  static Future<bool> start({
    required ValueChanged<String> onTranscript,
    ValueChanged<String>? onError,
    VoidCallback? onEnd,
  }) async {
    stop();
    final ctor = _getConstructor();
    if (ctor == null) {
      onError?.call(
        'Dictée directe indisponible sur ce navigateur. Utilisez le micro de votre clavier.',
      );
      onEnd?.call();
      return false;
    }

    try {
      final rec = ctor.callAsConstructor<JSObject>();
      rec['lang'] = 'fr-FR'.toJS;
      rec['continuous'] = true.toJS;
      rec['interimResults'] = true.toJS;

      rec['onresult'] = ((JSObject event) {
        final results = event['results'];
        if (results == null || results.isUndefinedOrNull) return;
        final resultsObj = results as JSObject;
        final len = (resultsObj['length'] as JSNumber?)?.toDartInt ?? 0;
        final buf = StringBuffer();
        for (var i = 0; i < len; i++) {
          final item = resultsObj.getProperty(i.toJS);
          if (item == null || item.isUndefinedOrNull) continue;
          final alt = (item as JSObject).getProperty(0.toJS);
          if (alt == null || alt.isUndefinedOrNull) continue;
          final transcript = (alt as JSObject)['transcript'];
          if (transcript != null && !transcript.isUndefinedOrNull) {
            final text = (transcript as JSString).toDart.trim();
            if (text.isNotEmpty) {
              if (buf.isNotEmpty) buf.write(' ');
              buf.write(text);
            }
          }
        }
        final full = buf.toString().trim();
        if (full.isNotEmpty) onTranscript(full);
      }).toJS;

      rec['onerror'] = ((JSObject event) {
        final err = (event['error'] as JSString?)?.toDart ?? '';
        if (err == 'not-allowed' || err == 'service-not-allowed') {
          onError?.call('Autorisez le micro dans les réglages du navigateur.');
        } else if (err != 'no-speech' && err != 'aborted') {
          onError?.call('Micro indisponible ($err).');
        }
      }).toJS;

      rec['onend'] = (() {
        _recognition = null;
        onEnd?.call();
      }).toJS;

      _recognition = rec;
      rec.callMethod('start'.toJS);
      return true;
    } catch (e) {
      _recognition = null;
      onError?.call('Impossible de démarrer la dictée : $e');
      onEnd?.call();
      return false;
    }
  }

  static void stop() {
    final rec = _recognition;
    if (rec != null) {
      _recognition = null;
      try {
        rec.callMethod('stop'.toJS);
      } catch (_) {}
    }
  }
}
