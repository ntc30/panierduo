import 'haptics_stub.dart'
    if (dart.library.io) 'haptics_io.dart'
    if (dart.library.js_interop) 'haptics_web.dart' as impl;

/// Service de retour haptique compatible Android / iOS / Web (sans bloquer le build Web).
class AppHaptics {
  AppHaptics._();

  static Future<void> light() => impl.hapticLight();
  static Future<void> medium() => impl.hapticMedium();
  static Future<void> success() => impl.hapticSuccess();
}
