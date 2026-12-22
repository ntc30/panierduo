import 'package:wakelock_plus/wakelock_plus.dart';

/// Garde l'écran éveillé en mode Courses (Android, iOS et Web Screen Wake Lock API).
class WakelockService {
  WakelockService._();

  static Future<void> setEnabled(bool enabled) async {
    try {
      if (enabled) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {
      // Certains navigateurs mobiles sans HTTPS peuvent refuser la Wake Lock API.
    }
  }
}
