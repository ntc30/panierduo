import 'package:flutter/material.dart';

import '../../../core/constants/app_units.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/product.dart';
import '../../../data/models/shopping_list.dart';

/// Assistant de création d'une nouvelle liste avec sélection rapide
/// des produits "Les plus achetés" et "Favoris" (quantité habituelle pré-remplie).
class NewListSheet extends StatefulWidget {
  const NewListSheet({
    super.key,
    required this.favorites,
    required this.mostPurchased,
    required this.onCreate,
  });

  final List<Product> favorites;
  final List<Product> mostPurchased;
  final void Function({
    required String name,
    required ShoppingListVisibility visibility,
    String? colorHex,
    required List<Product> preselectedProducts,
  }) onCreate;

  @override
  State<NewListSheet> createState() => _NewListSheetState();
}

class _NewListSheetState extends State<NewListSheet> {
  final _nameCtrl = TextEditingController();
  ShoppingListVisibility _visibility = ShoppingListVisibility.household;
  String? _selectedColorHex = AppColors.listPalette.first;
  final Set<String> _selectedIds = {};

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final top = widget.mostPurchased.take(10).toList();
    final favOnly = widget.favorites
        .where((f) => !top.any((t) => t.id == f.id))
        .toList();

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Nouvelle liste', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 14),
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Nom de la liste',
                hintText: 'Ex: Courses semaine, Soirée raclette…',
              ),
            ),
            const SizedBox(height: 14),
            SegmentedButton<ShoppingListVisibility>(
              segments: const [
                ButtonSegment(
                  value: ShoppingListVisibility.household,
                  icon: Icon(Icons.group_rounded, size: 17),
                  label: Text('Partagée (foyer)'),
                ),
                ButtonSegment(
                  value: ShoppingListVisibility.personal,
                  icon: Icon(Icons.lock_outline_rounded, size: 17),
                  label: Text('Personnelle'),
                ),
              ],
              selected: {_visibility},
              onSelectionChanged: (sel) => setState(() => _visibility = sel.first),
            ),
            const SizedBox(height: 16),
            Text(
              'Couleur de la liste',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontSize: 13.5),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: AppColors.listPalette.map((hex) {
                final c = AppColors.fromHex(hex);
                final selected = _selectedColorHex == hex;
                return GestureDetector(
                  onTap: () => setState(() => _selectedColorHex = hex),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: selected
                          ? Border.all(color: cs.onSurface, width: 2.5)
                          : Border.all(
                              color: Colors.black.withValues(alpha: 0.12),
                            ),
                    ),
                    child: selected
                        ? Icon(
                            Icons.check_rounded,
                            size: 15,
                            color: c.computeLuminance() > 0.55
                                ? Colors.black87
                                : Colors.white,
                          )
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Text(
                  'Vos essentiels / Les plus achetés',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Spacer(),
                if (_selectedIds.isNotEmpty)
                  Text(
                    '${_selectedIds.length} choisi${_selectedIds.length > 1 ? 's' : ''}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: cs.primary,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: top.map((p) {
                final selected = _selectedIds.contains(p.id);
                return FilterChip(
                  selected: selected,
                  label: Text(
                    '${p.name} • ${AppUnits.formatQuantity(p.defaultQuantity)} ${p.defaultUnit}',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  onSelected: (v) => setState(() {
                    if (v) {
                      _selectedIds.add(p.id);
                    } else {
                      _selectedIds.remove(p.id);
                    }
                  }),
                );
              }).toList(),
            ),
            if (favOnly.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                'Autres favoris',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: favOnly.map((p) {
                  final selected = _selectedIds.contains(p.id);
                  return FilterChip(
                    selected: selected,
                    label: Text(p.name),
                    onSelected: (v) => setState(() {
                      if (v) {
                        _selectedIds.add(p.id);
                      } else {
                        _selectedIds.remove(p.id);
                      }
                    }),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  final name = _nameCtrl.text.trim();
                  if (name.isEmpty) return;
                  final allKnown = [...widget.mostPurchased, ...widget.favorites];
                  final unique = <String, Product>{};
                  for (final p in allKnown) {
                    if (_selectedIds.contains(p.id)) unique[p.id] = p;
                  }
                  widget.onCreate(
                    name: name,
                    visibility: _visibility,
                    colorHex: _selectedColorHex,
                    preselectedProducts: unique.values.toList(),
                  );
                  Navigator.pop(context);
                },
                icon: const Icon(Icons.add_rounded),
                label: Text(
                  _selectedIds.isEmpty
                      ? 'Créer la liste'
                      : 'Créer avec ${_selectedIds.length} article${_selectedIds.length > 1 ? 's' : ''}',
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
