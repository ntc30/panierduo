import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../seed/initial_seed.dart';
import 'shopping_repository.dart';

/// Persistance hors-ligne rapide compatible Android, iOS et Web PWA.
class LocalShoppingRepository implements ShoppingRepository {
  LocalShoppingRepository({
    this.storageKey = 'panierduo_snapshot_v1',
    this.seedWhenEmpty = true,
  });

  final String storageKey;
  final bool seedWhenEmpty;

  @override
  Future<AppSnapshot> loadSnapshot() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        return AppSnapshot.fromJson(decoded);
      } catch (_) {
        // Si le schéma local évolue ou est corrompu, on repart proprement.
      }
    }
    if (!seedWhenEmpty) {
      return AppSnapshot.empty();
    }
    final seed = InitialSeed.create();
    await saveSnapshot(seed);
    return seed;
  }

  @override
  Future<void> saveSnapshot(AppSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(snapshot.toJson()));
  }

  @override
  Future<void> resetDemoData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(storageKey);
  }
}
