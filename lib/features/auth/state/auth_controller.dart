import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;
import 'package:uuid/uuid.dart';

import '../../../core/platform/push_notification_service.dart';
import '../../../data/repositories/supabase_shopping_repository.dart';
import '../../../data/seed/initial_seed.dart';

/// Compte authentifié (local SHA-256 en fallback, ou Supabase Auth en mode cloud).
class LocalAuthAccount {
  const LocalAuthAccount({
    required this.userId,
    required this.displayName,
    required this.email,
    required this.passwordHash,
    required this.colorHex,
    required this.createdAt,
  });

  final String userId;
  final String displayName;
  final String email;
  final String passwordHash;
  final String colorHex;
  final DateTime createdAt;

  LocalAuthAccount copyWith({
    String? displayName,
    String? colorHex,
    String? passwordHash,
  }) =>
      LocalAuthAccount(
        userId: userId,
        displayName: displayName ?? this.displayName,
        email: email,
        passwordHash: passwordHash ?? this.passwordHash,
        colorHex: colorHex ?? this.colorHex,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'display_name': displayName,
        'email': email,
        'password_hash': passwordHash,
        'color_hex': colorHex,
        'created_at': createdAt.toIso8601String(),
      };

  factory LocalAuthAccount.fromJson(Map<String, dynamic> json) => LocalAuthAccount(
        userId: json['user_id'] as String,
        displayName: json['display_name'] as String,
        email: json['email'] as String,
        passwordHash: json['password_hash'] as String,
        colorHex: json['color_hex'] as String? ?? '#10B981',
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ?? DateTime.now(),
      );
}

class AuthState {
  const AuthState({
    required this.isLoading,
    required this.accounts,
    this.sessionUserId,
    this.needsHouseholdOnboarding = false,
    this.isCloudMode = false,
  });

  final bool isLoading;
  final List<LocalAuthAccount> accounts;
  final String? sessionUserId;
  final bool needsHouseholdOnboarding;
  final bool isCloudMode;

  bool get isAuthenticated => sessionUserId != null;

  LocalAuthAccount? get currentAccount {
    if (sessionUserId == null) return null;
    for (final a in accounts) {
      if (a.userId == sessionUserId) return a;
    }
    return null;
  }

  AuthState copyWith({
    bool? isLoading,
    List<LocalAuthAccount>? accounts,
    String? sessionUserId,
    bool clearSession = false,
    bool? needsHouseholdOnboarding,
    bool? isCloudMode,
  }) {
    return AuthState(
      isLoading: isLoading ?? this.isLoading,
      accounts: accounts ?? this.accounts,
      sessionUserId: clearSession ? null : (sessionUserId ?? this.sessionUserId),
      needsHouseholdOnboarding:
          needsHouseholdOnboarding ?? this.needsHouseholdOnboarding,
      isCloudMode: isCloudMode ?? this.isCloudMode,
    );
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);

class AuthController extends Notifier<AuthState> {
  static const _accountsKey = 'panierduo_accounts_v1';
  static const _sessionKey = 'panierduo_session_user_id_v1';
  static const _uuid = Uuid();
  bool _initialized = false;
  StreamSubscription<dynamic>? _supabaseSub;

  static String hashPassword(String email, String password) {
    final normalized = '${email.trim().toLowerCase()}::$password::panierduo_salt_v1';
    return sha256.convert(utf8.encode(normalized)).toString();
  }

  static List<LocalAuthAccount> _seedAccounts() {
    final now = DateTime.now();
    return [
      LocalAuthAccount(
        userId: InitialSeed.camilleId,
        displayName: 'Camille',
        email: 'camille@panierduo.fr',
        passwordHash: hashPassword('camille@panierduo.fr', 'demo1234'),
        colorHex: '#10B981',
        createdAt: now.subtract(const Duration(days: 60)),
      ),
      LocalAuthAccount(
        userId: InitialSeed.lucasId,
        displayName: 'Lucas',
        email: 'lucas@panierduo.fr',
        passwordHash: hashPassword('lucas@panierduo.fr', 'demo1234'),
        colorHex: '#38BDF8',
        createdAt: now.subtract(const Duration(days: 58)),
      ),
    ];
  }

  @override
  AuthState build() {
    ref.onDispose(() {
      _supabaseSub?.cancel();
    });
    if (!_initialized) {
      _initialized = true;
      Future.microtask(_load);
    }
    return AuthState(
      isLoading: true,
      accounts: const [],
      isCloudMode: SupabaseConfig.isInitialized,
    );
  }

  Future<void> _load() async {
    final client = SupabaseConfig.clientOrNull;
    if (client != null) {
      await _initSupabaseAuth(client);
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    List<LocalAuthAccount> accounts;
    final rawAccounts = prefs.getString(_accountsKey);
    if (rawAccounts != null && rawAccounts.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawAccounts) as List<dynamic>;
        accounts = decoded
            .map((e) => LocalAuthAccount.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        accounts = _seedAccounts();
      }
    } else {
      accounts = _seedAccounts();
      await prefs.setString(
        _accountsKey,
        jsonEncode(accounts.map((a) => a.toJson()).toList()),
      );
    }

    final sessionUserId = prefs.getString(_sessionKey);
    final validSession = sessionUserId != null &&
        accounts.any((a) => a.userId == sessionUserId);

    state = AuthState(
      isLoading: false,
      accounts: accounts,
      sessionUserId: validSession ? sessionUserId : null,
      needsHouseholdOnboarding: false,
      isCloudMode: false,
    );
  }

  Future<void> _initSupabaseAuth(SupabaseClient client) async {
    _supabaseSub?.cancel();
    _supabaseSub = client.auth.onAuthStateChange.listen((data) {
      unawaited(_syncSupabaseUser(client, data.session?.user));
    });
    await _syncSupabaseUser(client, client.auth.currentUser);
  }

  Future<void> _syncSupabaseUser(SupabaseClient client, User? user) async {
    if (user == null) {
      state = const AuthState(
        isLoading: false,
        accounts: [],
        isCloudMode: true,
      );
      return;
    }

    final syncService = SupabaseSyncService(client);
    bool needsOnboarding = false;
    try {
      await syncService.ensureProfile();
      final hhId = await syncService.fetchUserHouseholdId();
      needsOnboarding = hhId == null;
    } catch (_) {
      needsOnboarding = false;
    }

    final meta = user.userMetadata ?? const {};
    final displayName = (meta['display_name'] ??
            meta['full_name'] ??
            meta['name'] ??
            user.email?.split('@').first ??
            'Membre')
        .toString();
    final colorHex = (meta['color'] ?? '#10B981').toString();

    final cloudAccount = LocalAuthAccount(
      userId: user.id,
      displayName: displayName,
      email: user.email ?? '',
      passwordHash: '',
      colorHex: colorHex,
      createdAt: DateTime.tryParse(user.createdAt) ?? DateTime.now(),
    );

    state = AuthState(
      isLoading: false,
      accounts: [cloudAccount],
      sessionUserId: user.id,
      needsHouseholdOnboarding: needsOnboarding,
      isCloudMode: true,
    );
  }

  Future<void> _persistAccounts(List<LocalAuthAccount> accounts) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _accountsKey,
      jsonEncode(accounts.map((a) => a.toJson()).toList()),
    );
  }

  Future<void> _persistSession(String? userId) async {
    final prefs = await SharedPreferences.getInstance();
    if (userId == null) {
      await prefs.remove(_sessionKey);
    } else {
      await prefs.setString(_sessionKey, userId);
    }
  }

  /// Connexion avec Google via Supabase OAuth (Web + Android + iOS).
  /// Retourne `null` en cas de lancement réussi, ou un message d'erreur.
  Future<String?> signInWithGoogle() async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) {
      return 'Ajoutez vos clés Supabase dans supabase_config.json pour activer Google Sign-In.';
    }
    try {
      final redirectUrl = kIsWeb
          ? '${Uri.base.origin}/'
          : SupabaseConfig.mobileRedirectUri;
      final launched = await client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: redirectUrl,
        authScreenLaunchMode: kIsWeb
            ? LaunchMode.platformDefault
            : LaunchMode.externalApplication,
      );
      if (!launched) {
        return 'Impossible d’ouvrir la page de connexion Google.';
      }
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return 'Erreur Google Sign-In : $e';
    }
  }

  /// Retourne `null` en cas de succès, ou un message d'erreur lisible.
  Future<String?> signUp({
    required String displayName,
    required String email,
    required String password,
    required String colorHex,
  }) async {
    final cleanName = displayName.trim();
    final cleanEmail = email.trim().toLowerCase();

    if (cleanName.length < 2) {
      return 'Veuillez saisir un prénom d’au moins 2 caractères.';
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(cleanEmail)) {
      return 'Adresse email invalide.';
    }
    if (password.length < 6) {
      return 'Le mot de passe doit contenir au moins 6 caractères.';
    }

    // Mode Supabase Cloud
    final client = SupabaseConfig.clientOrNull;
    if (client != null) {
      try {
        final res = await client.auth.signUp(
          email: cleanEmail,
          password: password,
          emailRedirectTo: kIsWeb
              ? '${Uri.base.origin}/'
              : SupabaseConfig.mobileRedirectUri,
          data: {
            'display_name': cleanName,
            'color': colorHex,
          },
        );
        if (res.session == null) {
          return 'Compte créé ! Vérifiez votre boîte mail pour confirmer votre adresse.';
        }
        return null;
      } on AuthException catch (e) {
        return e.message;
      } catch (e) {
        return 'Erreur inscription : $e';
      }
    }

    // Fallback local
    if (state.accounts.any((a) => a.email.toLowerCase() == cleanEmail)) {
      return 'Un compte existe déjà avec cet email.';
    }

    final newAccount = LocalAuthAccount(
      userId: 'user_${_uuid.v4().substring(0, 8)}',
      displayName: cleanName,
      email: cleanEmail,
      passwordHash: hashPassword(cleanEmail, password),
      colorHex: colorHex,
      createdAt: DateTime.now(),
    );

    final updated = [...state.accounts, newAccount];
    await _persistAccounts(updated);
    await _persistSession(newAccount.userId);

    state = state.copyWith(
      accounts: updated,
      sessionUserId: newAccount.userId,
      needsHouseholdOnboarding: true,
    );
    return null;
  }

  /// Retourne `null` en cas de succès, ou un message d'erreur lisible.
  Future<String?> signIn({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();

    final client = SupabaseConfig.clientOrNull;
    if (client != null) {
      try {
        await client.auth.signInWithPassword(
          email: cleanEmail,
          password: password,
        );
        return null;
      } on AuthException catch (e) {
        return e.message;
      } catch (e) {
        return 'Erreur de connexion : $e';
      }
    }

    final matching = state.accounts.where((a) => a.email.toLowerCase() == cleanEmail);
    if (matching.isEmpty) {
      return 'Aucun compte trouvé avec cet email.';
    }
    final account = matching.first;
    if (account.passwordHash != hashPassword(cleanEmail, password)) {
      return 'Mot de passe incorrect.';
    }

    await _persistSession(account.userId);
    state = state.copyWith(
      sessionUserId: account.userId,
      needsHouseholdOnboarding: false,
    );
    return null;
  }

  Future<String?> sendPasswordReset(String email) async {
    final clean = email.trim().toLowerCase();
    if (clean.isEmpty) return 'Veuillez saisir votre email.';
    final client = SupabaseConfig.clientOrNull;
    if (client != null) {
      try {
        await client.auth.resetPasswordForEmail(
          clean,
          redirectTo: kIsWeb
              ? '${Uri.base.origin}/'
              : SupabaseConfig.mobileRedirectUri,
        );
        return null;
      } on AuthException catch (e) {
        return e.message;
      }
    }
    return emailExists(clean)
        ? 'Compte trouvé ! Mot de passe démo : demo1234.'
        : 'Aucun compte associé à cet email.';
  }

  Future<void> signInDemo() async {
    final camille = state.accounts.firstWhere(
      (a) => a.userId == InitialSeed.camilleId,
      orElse: () => state.accounts.first,
    );
    await _persistSession(camille.userId);
    state = state.copyWith(
      sessionUserId: camille.userId,
      needsHouseholdOnboarding: false,
    );
  }

  Future<void> completeOnboarding() async {
    state = state.copyWith(needsHouseholdOnboarding: false);
  }

  Future<void> updateProfile({
    required String displayName,
    required String colorHex,
  }) async {
    final uid = state.sessionUserId;
    if (uid == null) return;
    final cleanName = displayName.trim();
    if (cleanName.isEmpty) return;

    final client = SupabaseConfig.clientOrNull;
    if (client != null) {
      await SupabaseSyncService(client).updateUserProfile(
        displayName: cleanName,
        colorHex: colorHex,
      );
    } else {
      final updated = state.accounts
          .map((a) => a.userId == uid
              ? a.copyWith(displayName: cleanName, colorHex: colorHex)
              : a)
          .toList();
      await _persistAccounts(updated);
      state = state.copyWith(accounts: updated);
      return;
    }

    final updated = state.accounts
        .map((a) => a.userId == uid
            ? a.copyWith(displayName: cleanName, colorHex: colorHex)
            : a)
        .toList();
    state = state.copyWith(accounts: updated);
  }

  Future<void> signOut() async {
    final client = SupabaseConfig.clientOrNull;
    if (client != null) {
      await PushNotificationService.unregisterOnSignOut();
      await client.auth.signOut();
      return;
    }
    await _persistSession(null);
    state = state.copyWith(clearSession: true, needsHouseholdOnboarding: false);
  }

  Future<void> deleteCurrentAccount() async {
    final client = SupabaseConfig.clientOrNull;
    if (client != null) {
      // Sur Supabase, la suppression définitive passe idéalement par une Edge Function.
      // Ici on déconnecte proprement en mode MVP.
      await PushNotificationService.unregisterOnSignOut();
      await client.auth.signOut();
      return;
    }
    final uid = state.sessionUserId;
    if (uid == null) return;
    final updated = state.accounts.where((a) => a.userId != uid).toList();
    await _persistAccounts(updated);
    await _persistSession(null);
    state = state.copyWith(
      accounts: updated,
      clearSession: true,
      needsHouseholdOnboarding: false,
    );
  }

  bool emailExists(String email) {
    final clean = email.trim().toLowerCase();
    return state.accounts.any((a) => a.email.toLowerCase() == clean);
  }
}
