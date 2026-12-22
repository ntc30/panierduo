import 'pwa_install_stub.dart'
    if (dart.library.js_interop) 'pwa_install_web.dart' as impl;

enum InstallPlatform { android, ios, desktop }

/// Service cross-platform de détection et déclenchement d'installation PWA.
class PwaInstallService {
  PwaInstallService._();

  static void init() => impl.initInstallPrompt();

  static bool get isStandalone => impl.isStandaloneMode();

  static bool get canTriggerNativePrompt => impl.canPromptInstall();

  static InstallPlatform get platform => impl.detectInstallPlatform();

  static Future<bool> triggerNativeInstall() => impl.triggerPromptInstall();
}
