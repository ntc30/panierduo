import 'package:shared_preferences/shared_preferences.dart';

/// Persiste le code d'invitation reçu via `?invite=CODE` même à travers
/// l'écran de connexion et la redirection Google OAuth.
class InviteLinkService {
  InviteLinkService._();

  static const String _key = 'smartpanier_pending_invite_code_v1';
  static String? _cachedCode;

  static String? get pendingCode => _cachedCode;

  /// À appeler au démarrage dans `main.dart` avant `runApp`.
  static Future<void> captureFromUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final rawUrlCode = Uri.base.queryParameters['invite']?.trim().toUpperCase();
    if (rawUrlCode != null && rawUrlCode.length >= 4) {
      _cachedCode = rawUrlCode;
      await prefs.setString(_key, rawUrlCode);
      return;
    }
    final stored = prefs.getString(_key)?.trim().toUpperCase();
    _cachedCode = (stored != null && stored.length >= 4) ? stored : null;
  }

  static Future<String?> readPending() async {
    if (_cachedCode != null && _cachedCode!.isNotEmpty) return _cachedCode;
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_key)?.trim().toUpperCase();
    _cachedCode = (stored != null && stored.length >= 4) ? stored : null;
    return _cachedCode;
  }

  static Future<void> clear() async {
    _cachedCode = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
