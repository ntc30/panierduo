import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../data/repositories/supabase_shopping_repository.dart';
import 'system_notifications.dart';

/// Handler exécuté en arrière-plan / écran verrouillé (Android/iOS).
@pragma('vm:entry-point')
Future<void> smartPanierBackgroundMessageHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {}
}

/// Configuration publique Firebase Cloud Messaging (projet `smartpanier-2eeb1`).
/// Ne contient AUCUNE clé privée serveur (la clé privée est stockée uniquement
/// dans Supabase Edge Functions Secrets : `FIREBASE_SERVICE_ACCOUNT_JSON`).
class PushNotificationService {
  PushNotificationService._();

  static const String projectId = 'smartpanier-2eeb1';
  static const String messagingSenderId = '112136437507';
  static const String storageBucket = 'smartpanier-2eeb1.firebasestorage.app';

  /// Clé publique VAPID générée dans Firebase Console → Cloud Messaging → Web Push.
  static const String webVapidKey =
      'BIZ6VDtYW-Px9u9-4ho3G0erD1kca-4Pcd9cB-yXzptuachLX1b4EQCduIpL-rh1KChPM1MPMi3YfFAULdbQDvg';

  /// App ID Web (`1:112136437507:web:...`) — projet `smartpanier-2eeb1`.
  static const String webAppId = String.fromEnvironment(
    'FIREBASE_WEB_APP_ID',
    defaultValue: '1:112136437507:web:9b744717cd37fd8f56f336',
  );

  /// API key Web publique (peut être surchargée via `--dart-define=FIREBASE_WEB_API_KEY=...`).
  static const String webApiKey = String.fromEnvironment(
    'FIREBASE_WEB_API_KEY',
    defaultValue: 'AIzaSyCO2GTpYPeIyD8fsGhywZwfedWpq4Vk12k',
  );

  static bool _initialized = false;
  static bool _messagingReady = false;
  static bool _listenersAttached = false;
  static String? _lastRegisteredKey;
  static String? _lastToken;
  static SupabaseSyncService? _activeCloud;
  static String? _activeHouseholdId;
  static void Function({String? listId, String? title, String? body})?
      _onOpenCallback;
  static ({String? listId, String? title, String? body})? _pendingOpenPayload;

  /// Branche la navigation à exécuter lorsqu'une notification push est touchée.
  static void setOnOpenCallback(
    void Function({String? listId, String? title, String? body})? callback,
  ) {
    _onOpenCallback = callback;
    final pending = _pendingOpenPayload;
    if (callback != null && pending != null) {
      _pendingOpenPayload = null;
      callback(
        listId: pending.listId,
        title: pending.title,
        body: pending.body,
      );
    }
  }

  static void _dispatchOpenFromMessage(RemoteMessage message) {
    final rawListId = message.data['list_id']?.toString().trim();
    final listId = (rawListId != null && rawListId.isNotEmpty) ? rawListId : null;
    final title =
        message.notification?.title ?? message.data['title']?.toString();
    final body = message.notification?.body ?? message.data['body']?.toString();
    final cb = _onOpenCallback;
    if (cb != null) {
      cb(listId: listId, title: title, body: body);
    } else {
      _pendingOpenPayload = (listId: listId, title: title, body: body);
    }
  }

  static bool get isSupportedOnPlatform {
    if (kIsWeb) return webAppId.trim().isNotEmpty;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  static bool get isReady => _messagingReady;

  static String get _platformLabel {
    if (kIsWeb) return 'web';
    if (defaultTargetPlatform == TargetPlatform.android) return 'android';
    if (defaultTargetPlatform == TargetPlatform.iOS) return 'ios';
    return 'web';
  }

  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      if (kIsWeb) {
        if (webAppId.trim().isEmpty) {
          debugPrint('FCM Web en attente de FIREBASE_WEB_APP_ID.');
          return;
        }
        if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp(
            options: const FirebaseOptions(
              apiKey: webApiKey,
              appId: webAppId,
              messagingSenderId: messagingSenderId,
              projectId: projectId,
              authDomain: '$projectId.firebaseapp.com',
              storageBucket: storageBucket,
            ),
          );
        }
      } else if (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS) {
        if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp();
        }
        FirebaseMessaging.onBackgroundMessage(
          smartPanierBackgroundMessageHandler,
        );
      } else {
        return;
      }

      _messagingReady = true;
      _attachListeners();
    } catch (e) {
      debugPrint('PushNotificationService.initialize skipped: $e');
    }
  }

  static void _attachListeners() {
    if (_listenersAttached || !_messagingReady) return;
    _listenersAttached = true;

    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
      final cloud = _activeCloud;
      final householdId = _activeHouseholdId;
      if (cloud != null && householdId != null && newToken.trim().isNotEmpty) {
        _lastToken = newToken.trim();
        _lastRegisteredKey = '$householdId|$newToken';
        unawaited(
          cloud.upsertPushToken(
            householdId: householdId,
            token: newToken,
            platform: _platformLabel,
          ),
        );
      }
    });

    FirebaseMessaging.onMessage.listen((message) {
      final title = message.notification?.title ?? message.data['title']?.toString();
      final body = message.notification?.body ?? message.data['body']?.toString();
      if (title != null && title.trim().isNotEmpty && !kIsWeb) {
        // Sur Web, Realtime déclenche déjà SystemNotifications.show quand l'onglet est ouvert.
        unawaited(SystemNotifications.show(title: title, body: body));
      }
    });

    // Ouverture au clic sur une notification quand l'app est en arrière-plan.
    FirebaseMessaging.onMessageOpenedApp.listen(_dispatchOpenFromMessage);

    // Ouverture au clic sur une notification quand l'app était complètement fermée.
    unawaited(
      FirebaseMessaging.instance.getInitialMessage().then((initial) {
        if (initial != null) _dispatchOpenFromMessage(initial);
      }).catchError((_) {}),
    );
  }

  /// Enregistre automatiquement le jeton FCM si l'utilisateur a déjà autorisé les notifications.
  static Future<void> registerIfPermitted({
    required SupabaseSyncService cloud,
    required String householdId,
  }) async {
    _activeCloud = cloud;
    _activeHouseholdId = householdId;
    if (!_messagingReady) return;

    try {
      final settings = await FirebaseMessaging.instance.getNotificationSettings();
      final allowed =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional;
      if (!allowed) return;

      await _fetchAndUpsertToken(cloud: cloud, householdId: householdId);
    } catch (e) {
      debugPrint('PushNotificationService.registerIfPermitted error: $e');
    }
  }

  /// Demande la permission système puis enregistre le jeton FCM dans Supabase.
  static Future<NotificationPermissionStatus> requestAndRegister({
    required SupabaseSyncService? cloud,
    required String? householdId,
  }) async {
    if (cloud != null && householdId != null) {
      _activeCloud = cloud;
      _activeHouseholdId = householdId;
    }

    if (!_messagingReady) {
      return SystemNotifications.requestPermission();
    }

    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        if (cloud != null && householdId != null) {
          await _fetchAndUpsertToken(cloud: cloud, householdId: householdId);
        }
        return NotificationPermissionStatus.granted;
      }
      if (settings.authorizationStatus == AuthorizationStatus.denied ||
          settings.authorizationStatus == AuthorizationStatus.deniedPermanently) {
        return NotificationPermissionStatus.denied;
      }
      return NotificationPermissionStatus.prompt;
    } catch (e) {
      debugPrint('PushNotificationService.requestAndRegister error: $e');
      return SystemNotifications.requestPermission();
    }
  }

  static Future<NotificationPermissionStatus> getPermissionStatus() async {
    if (!_messagingReady) return SystemNotifications.permission;
    try {
      final settings = await FirebaseMessaging.instance.getNotificationSettings();
      return switch (settings.authorizationStatus) {
        AuthorizationStatus.authorized ||
        AuthorizationStatus.provisional =>
          NotificationPermissionStatus.granted,
        AuthorizationStatus.denied ||
        AuthorizationStatus.deniedPermanently =>
          NotificationPermissionStatus.denied,
        AuthorizationStatus.notDetermined => NotificationPermissionStatus.prompt,
      };
    } catch (_) {
      return SystemNotifications.permission;
    }
  }

  /// Supprime le jeton FCM enregistré avant la déconnexion pour éviter tout conflit RLS
  /// si un autre compte se connecte sur le même téléphone / navigateur.
  static Future<void> unregisterOnSignOut() async {
    final cloud = _activeCloud;
    final token = _lastToken;
    _lastRegisteredKey = null;
    _lastToken = null;
    _activeCloud = null;
    _activeHouseholdId = null;
    if (cloud != null && token != null && token.isNotEmpty) {
      try {
        await cloud.deletePushToken(token);
      } catch (e) {
        debugPrint('PushNotificationService.unregisterOnSignOut error: $e');
      }
    }
  }

  static Future<void> _fetchAndUpsertToken({
    required SupabaseSyncService cloud,
    required String householdId,
  }) async {
    final token = kIsWeb
        ? await FirebaseMessaging.instance.getToken(vapidKey: webVapidKey)
        : await FirebaseMessaging.instance.getToken();
    if (token == null || token.trim().isEmpty) return;

    _lastToken = token.trim();
    final key = '$householdId|$token';
    if (_lastRegisteredKey == key) return;
    _lastRegisteredKey = key;

    await cloud.upsertPushToken(
      householdId: householdId,
      token: token,
      platform: _platformLabel,
    );
  }
}
