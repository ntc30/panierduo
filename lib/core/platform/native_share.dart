import 'native_share_stub.dart'
    if (dart.library.js_interop) 'native_share_web.dart' as impl;

/// Ouvre le menu de partage natif du navigateur (Web Share API : WhatsApp, SMS, Mail…).
/// Retourne `true` si le menu natif s'est ouvert, `false` s'il faut copier dans le presse-papiers.
class NativeShareService {
  NativeShareService._();

  static Future<bool> share({
    required String title,
    required String text,
    String? url,
  }) =>
      impl.shareText(title: title, text: text, url: url);
}
