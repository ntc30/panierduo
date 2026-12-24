import 'package:flutter/foundation.dart';

/// Service de dictée vocale multi-plateforme (Web Speech API `fr-FR` sur Web).
class VoiceDictation {
  VoiceDictation._();

  static bool get isSupported => false;

  static Future<bool> start({
    required ValueChanged<String> onTranscript,
    ValueChanged<String>? onError,
    VoidCallback? onEnd,
  }) async {
    onError?.call(
      'Utilisez le micro de votre clavier (Gboard / iOS) pour dicter votre demande.',
    );
    onEnd?.call();
    return false;
  }

  static void stop() {}
}
