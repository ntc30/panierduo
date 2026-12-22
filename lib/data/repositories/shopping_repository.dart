import '../seed/initial_seed.dart';

/// Contrat abstrait permettant de basculer facilement du cache local (MVP)
/// vers Supabase (PostgreSQL + Auth + Realtime + RLS) sans toucher à l'UI.
abstract class ShoppingRepository {
  Future<AppSnapshot> loadSnapshot();
  Future<void> saveSnapshot(AppSnapshot snapshot);
  Future<void> resetDemoData();
}
