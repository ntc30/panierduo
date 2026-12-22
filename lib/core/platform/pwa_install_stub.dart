import 'pwa_install.dart';

void initInstallPrompt() {}

bool isStandaloneMode() => false;

bool canPromptInstall() => false;

InstallPlatform detectInstallPlatform() => InstallPlatform.desktop;

Future<bool> triggerPromptInstall() async => false;
