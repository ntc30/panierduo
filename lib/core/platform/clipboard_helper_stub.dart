import 'package:flutter/services.dart';

/// Copie du texte dans le presse-papiers (natif Android/iOS/Desktop).
class ClipboardHelper {
  ClipboardHelper._();

  static Future<bool> copy(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      return true;
    } catch (_) {
      return false;
    }
  }
}
