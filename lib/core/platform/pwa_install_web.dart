import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'pwa_install.dart';

@JS('window.__pwaDeferredPrompt')
external JSObject? get _deferredPrompt;

@JS('window.__triggerPwaInstall')
external JSPromise<JSBoolean> _triggerPwaInstallJs();

@JS('window.__isPwaStandalone')
external JSBoolean _isPwaStandaloneJs();

void initInstallPrompt() {
  // L'écouteur beforeinstallprompt est enregistré très tôt dans web/index.html.
}

bool isStandaloneMode() {
  try {
    return _isPwaStandaloneJs().toDart;
  } catch (_) {
    return false;
  }
}

bool canPromptInstall() {
  try {
    return _deferredPrompt != null;
  } catch (_) {
    return false;
  }
}

InstallPlatform detectInstallPlatform() {
  try {
    final ua = web.window.navigator.userAgent.toLowerCase();
    if (ua.contains('iphone') || ua.contains('ipad') || ua.contains('ipod')) {
      return InstallPlatform.ios;
    }
    if (ua.contains('android')) {
      return InstallPlatform.android;
    }
  } catch (_) {}
  return InstallPlatform.desktop;
}

Future<bool> triggerPromptInstall() async {
  try {
    final res = await _triggerPwaInstallJs().toDart;
    return res.toDart;
  } catch (_) {
    return false;
  }
}
