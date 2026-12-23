import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Liste de magasins / commerces courants prêts à utiliser (incluant Pharmacie).
class StoreDirectory {
  const StoreDirectory._();

  static const List<String> suggestions = [
    'Pharmacie',
    'Leclerc',
    'Carrefour',
    'Lidl',
    'Intermarché',
    'Auchan',
    'Super U',
    'Aldi',
    'Boulangerie',
    'Boucherie',
    'Primeur',
    'Poissonnerie',
    'Biocoop',
    'Grand Frais',
    'Picard',
    'Action',
    'Bricolage',
  ];

  static IconData iconForStore(String name) {
    final lower = name.trim().toLowerCase();
    if (lower.contains('pharma') || lower.contains('para')) {
      return Icons.local_pharmacy_rounded;
    }
    if (lower.contains('boulang') || lower.contains('pâtiss') || lower.contains('pain')) {
      return Icons.bakery_dining_rounded;
    }
    if (lower.contains('bouch') || lower.contains('charcut')) {
      return Icons.set_meal_rounded;
    }
    if (lower.contains('primeur') || lower.contains('bio') || lower.contains('frais')) {
      return Icons.eco_rounded;
    }
    if (lower.contains('brico') || lower.contains('leroy')) {
      return Icons.handyman_rounded;
    }
    if (lower.contains('poiss')) {
      return Icons.phishing_rounded;
    }
    return Icons.storefront_rounded;
  }
}

/// Stockage local léger des magasins personnalisés ajoutés par l'utilisateur.
class CustomStoresPrefs {
  const CustomStoresPrefs._();

  static const String _key = 'smartpanier_custom_stores_v1';

  static Future<List<String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_key) ?? const [];
  }

  static Future<void> add(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final current = List<String>.from(prefs.getStringList(_key) ?? const []);
    if (!current.any((s) => s.toLowerCase() == clean.toLowerCase())) {
      current.add(clean);
      current.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      await prefs.setStringList(_key, current);
    }
  }
}

final customStoresProvider =
    NotifierProvider<CustomStoresNotifier, List<String>>(CustomStoresNotifier.new);

class CustomStoresNotifier extends Notifier<List<String>> {
  bool _loaded = false;

  @override
  List<String> build() {
    if (!_loaded) {
      _loaded = true;
      Future.microtask(() async {
        final saved = await CustomStoresPrefs.load();
        state = saved;
      });
    }
    return const [];
  }

  Future<void> addStore(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    if (state.any((s) => s.toLowerCase() == clean.toLowerCase())) return;
    await CustomStoresPrefs.add(clean);
    final next = [...state, clean]
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    state = next;
  }
}

/// Petit dialogue d'ajout rapide d'un magasin (libre ou suggestion).
Future<String?> showAddStoreDialog(BuildContext context) async {
  final ctrl = TextEditingController();
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Ajouter un magasin'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: ctrl,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nom du magasin',
                hintText: 'Ex: Pharmacie, Leclerc, Boulangerie…',
                prefixIcon: Icon(Icons.storefront_rounded, size: 19),
              ),
              onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
            ),
            const SizedBox(height: 12),
            const Text(
              'Suggestions rapides',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: StoreDirectory.suggestions.map((s) {
                return ActionChip(
                  visualDensity: VisualDensity.compact,
                  avatar: Icon(StoreDirectory.iconForStore(s), size: 14),
                  label: Text(s, style: const TextStyle(fontSize: 11.5)),
                  onPressed: () => Navigator.pop(ctx, s),
                );
              }).toList(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
          child: const Text('Ajouter'),
        ),
      ],
    ),
  );
  ctrl.dispose();
  if (result == null || result.trim().isEmpty) return null;
  return result.trim();
}

/// Champ compact de sélection d'un magasin optionnel sur une fiche Article / Item.
class StoreSelectorField extends ConsumerWidget {
  const StoreSelectorField({
    super.key,
    required this.selectedStore,
    required this.onChanged,
    this.knownStores = const [],
  });

  final String? selectedStore;
  final ValueChanged<String?> onChanged;
  final List<String> knownStores;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final customStores = ref.watch(customStoresProvider);
    final merged = <String, String>{};
    for (final s in [
      ...knownStores,
      ...customStores,
      if (selectedStore != null && selectedStore!.trim().isNotEmpty)
        selectedStore!.trim(),
      ...StoreDirectory.suggestions.take(6),
    ]) {
      final clean = s.trim();
      if (clean.isNotEmpty) merged.putIfAbsent(clean.toLowerCase(), () => clean);
    }
    final ordered = merged.values.toList()
      ..sort((a, b) {
        final aSel = selectedStore?.toLowerCase() == a.toLowerCase();
        final bSel = selectedStore?.toLowerCase() == b.toLowerCase();
        if (aSel != bSel) return aSel ? -1 : 1;
        return a.toLowerCase().compareTo(b.toLowerCase());
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Magasin habituel (optionnel)',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 13.5),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              ChoiceChip(
                visualDensity: VisualDensity.compact,
                label: const Text('Aucun', style: TextStyle(fontSize: 12)),
                selected: selectedStore == null || selectedStore!.trim().isEmpty,
                onSelected: (_) => onChanged(null),
              ),
              for (final store in ordered)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    avatar: Icon(
                      StoreDirectory.iconForStore(store),
                      size: 14,
                      color: selectedStore?.toLowerCase() == store.toLowerCase()
                          ? cs.onPrimary
                          : cs.primary,
                    ),
                    label: Text(store, style: const TextStyle(fontSize: 12)),
                    selected: selectedStore?.toLowerCase() == store.toLowerCase(),
                    selectedColor: cs.primary,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      color: selectedStore?.toLowerCase() == store.toLowerCase()
                          ? cs.onPrimary
                          : cs.onSurface,
                    ),
                    onSelected: (_) => onChanged(store),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ActionChip(
                  visualDensity: VisualDensity.compact,
                  avatar: Icon(Icons.add_rounded, size: 15, color: cs.primary),
                  label: const Text('Autre', style: TextStyle(fontSize: 12)),
                  onPressed: () async {
                    final created = await showAddStoreDialog(context);
                    if (created != null) {
                      await ref.read(customStoresProvider.notifier).addStore(created);
                      onChanged(created);
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
