import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/platform/pwa_install.dart';

/// Feuille d'invitation à installer PanierDuo sur Android (PWA / APK) ou iOS (PWA Safari).
class InstallPromptSheet extends StatefulWidget {
  const InstallPromptSheet({super.key, this.isFirstLaunch = false});

  final bool isFirstLaunch;

  static const String _dismissKey = 'panierduo_install_prompt_dismissed_v1';
  static const String androidApkUrl =
      'https://github.com/ntc30/panierduo/releases/latest/download/panierduo-android.apk';

  static Future<bool> shouldAutoShow() async {
    if (!kIsWeb) return false;
    if (PwaInstallService.isStandalone) return false;
    final prefs = await SharedPreferences.getInstance();
    return !(prefs.getBool(_dismissKey) ?? false);
  }

  static Future<void> markDismissed() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_dismissKey, true);
  }

  @override
  State<InstallPromptSheet> createState() => _InstallPromptSheetState();
}

class _InstallPromptSheetState extends State<InstallPromptSheet> {
  late InstallPlatform _tab = PwaInstallService.platform == InstallPlatform.ios
      ? InstallPlatform.ios
      : InstallPlatform.android;
  bool _installing = false;

  Future<void> _installAndroidPwa() async {
    setState(() => _installing = true);
    final accepted = await PwaInstallService.triggerNativeInstall();
    if (!mounted) return;
    setState(() => _installing = false);
    if (accepted) {
      await InstallPromptSheet.markDismissed();
      if (mounted) Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sur Chrome : touchez ⋮ en haut à droite puis « Ajouter à l’écran d’accueil ».',
          ),
        ),
      );
    }
  }

  Future<void> _downloadAndroidApk() async {
    final uri = Uri.parse(InstallPromptSheet.androidApkUrl);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isIos = _tab == InstallPlatform.ios;
    final canNative = PwaInstallService.canTriggerNativePrompt;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 22),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.install_mobile_rounded,
                      color: cs.onPrimary,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Installer l’application',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          'Accès plein écran rapide, même hors-ligne en rayon',
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              SegmentedButton<InstallPlatform>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: InstallPlatform.android,
                    icon: Icon(Icons.android_rounded, size: 17),
                    label: Text('Android'),
                  ),
                  ButtonSegment(
                    value: InstallPlatform.ios,
                    icon: Icon(Icons.apple_rounded, size: 18),
                    label: Text('iPhone / iPad'),
                  ),
                ],
                selected: {_tab},
                onSelectionChanged: (sel) => setState(() => _tab = sel.first),
              ),
              const SizedBox(height: 16),

              if (!isIos) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainer,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: cs.outline.withValues(alpha: 0.65)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Version Web (PWA) — Recommandée',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        canNative
                            ? 'Installez l’icône directement sur votre écran d’accueil en 1 tap (mises à jour automatiques).'
                            : '1. Ouvrez dans Chrome\n2. Touchez ⋮ en haut à droite\n3. Touchez « Ajouter à l’écran d’accueil » ou « Installer l’application »',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.5,
                          color: cs.onSurface.withValues(alpha: 0.8),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _installing ? null : _installAndroidPwa,
                          icon: _installing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.download_rounded, size: 18),
                          label: Text(
                            canNative
                                ? 'Installer maintenant'
                                : 'Installer via Chrome',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: cs.outline.withValues(alpha: 0.65)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.android_rounded, size: 19),
                          SizedBox(width: 8),
                          Text(
                            'Application Android (.apk)',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Installez le fichier APK directement sur votre téléphone Android (notifications, retour haptique natif).',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: cs.onSurface.withValues(alpha: 0.72),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _downloadAndroidApk,
                          icon: const Icon(Icons.file_download_outlined, size: 18),
                          label: const Text('Télécharger l’APK Android'),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainer,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: cs.outline.withValues(alpha: 0.65)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Installation définitive & gratuite (Safari)',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                      const SizedBox(height: 8),
                      const _InstallStep(
                        num: '1',
                        text: 'Ouvrez ce lien dans Safari (pas Chrome/Instagram).',
                      ),
                      const _InstallStep(
                        num: '2',
                        text: 'Touchez l’icône Partager (carré avec flèche vers le haut).',
                      ),
                      const _InstallStep(
                        num: '3',
                        text: 'Choisissez « Sur l’écran d’accueil » puis « Ajouter ».',
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Contrairement à une app .ipa hors App Store (qui expire après 7 jours sans compte Apple à 99 €/an), la version Web PWA reste installée définitivement.',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.45,
                          color: cs.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 14),
              Row(
                children: [
                  if (widget.isFirstLaunch)
                    Expanded(
                      child: TextButton(
                        onPressed: () async {
                          await InstallPromptSheet.markDismissed();
                          if (context.mounted) Navigator.pop(context);
                        },
                        child: const Text('Ne plus afficher'),
                      ),
                    ),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Plus tard'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InstallStep extends StatelessWidget {
  const _InstallStep({required this.num, required this.text});

  final String num;
  final String text;

  Future<void> _downloadAndroidApk() async {
    final uri = Uri.parse(InstallPromptSheet.androidApkUrl);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Text(
              num,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: cs.primary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: cs.onSurface.withValues(alpha: 0.85),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
