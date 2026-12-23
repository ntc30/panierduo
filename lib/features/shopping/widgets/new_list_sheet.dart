import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_units.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/category.dart';
import '../../../data/models/product.dart';
import '../../../data/models/shopping_list.dart';
import '../../catalog/widgets/category_editor_sheet.dart';
import '../state/shopping_controller.dart';

/// Assistant de création d'une nouvelle liste avec sélection rapide
/// des modèles (Courses / Événements), personnes et produits favoris.
class NewListSheet extends ConsumerStatefulWidget {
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
    ShoppingListKind kind,
    DateTime? scheduledDate,
    String? colorHex,
    required List<Product> preselectedProducts,
  }) onCreate;

  @override
  ConsumerState<NewListSheet> createState() => _NewListSheetState();
}

class _NewListSheetState extends ConsumerState<NewListSheet> {
  final _nameCtrl = TextEditingController();
  ShoppingListVisibility _visibility = ShoppingListVisibility.household;
  ShoppingListKind _kind = ShoppingListKind.shopping;
  DateTime? _scheduledDate;
  String? _selectedColorHex = AppColors.listPalette.first;
  String? _selectedPersonName;
  final Set<String> _selectedIds = {};

  static const _months = [
    'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin',
    'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.',
  ];

  String _nameWithPerson(String rawBase, String? previousPerson, String? nextPerson) {
    var base = rawBase.trim();
    if (previousPerson != null && previousPerson.isNotEmpty) {
      final suffix = ' $previousPerson';
      if (base.toLowerCase().endsWith(suffix.toLowerCase())) {
        base = base.substring(0, base.length - suffix.length).trim();
      } else if (base.toLowerCase() == previousPerson.toLowerCase()) {
        base = '';
      }
    }
    if (nextPerson == null || nextPerson.isEmpty) return base;
    if (base.isEmpty) return nextPerson;
    if (base.toLowerCase().contains(nextPerson.toLowerCase())) return base;
    return '$base $nextPerson';
  }

  void _selectPerson(String personName) {
    setState(() {
      final prev = _selectedPersonName;
      final next = (prev?.toLowerCase() == personName.toLowerCase())
          ? null
          : personName;
      _nameCtrl.text = _nameWithPerson(_nameCtrl.text, prev, next);
      _selectedPersonName = next;
    });
  }

  void _applyTemplate(ShoppingListTemplate tpl) {
    setState(() {
      _kind = tpl.kind;
      _selectedColorHex = tpl.colorHex;
      if (tpl.kind.isEvent) {
        _selectedIds.clear();
        _nameCtrl.text = _nameWithPerson(tpl.name, null, _selectedPersonName);
      } else {
        _selectedPersonName = null;
        _nameCtrl.text = tpl.name;
      }
    });
  }

  Future<void> _addCustomPerson() async {
    final result = await CategoryEditorSheet.show(
      context,
      initialKind: CategoryKind.person,
      canDelete: false,
    );
    if (result == null || result.name.trim().isEmpty) return;
    final cleanName = result.name.trim();
    ref.read(shoppingControllerProvider.notifier).addCustomCategory(
          name: cleanName,
          iconName: result.iconName,
          colorHex: result.colorHex,
          kind: CategoryKind.person,
        );
    if (!mounted) return;
    setState(() {
      final prev = _selectedPersonName;
      _nameCtrl.text = _nameWithPerson(_nameCtrl.text, prev, cleanName);
      _selectedPersonName = cleanName;
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final state = ref.watch(shoppingControllerProvider);
    final controller = ref.read(shoppingControllerProvider.notifier);
    final savedPeople = state.sortedCategories
        .where((c) => c.kind == CategoryKind.person)
        .toList();
    final savedNamesLower = savedPeople
        .map((c) => c.name.trim().toLowerCase())
        .toSet();
    final suggestedPeople = ShoppingCategory.suggestions
        .where((s) =>
            s.kind == CategoryKind.person &&
            !savedNamesLower.contains(s.name.trim().toLowerCase()))
        .toList();
    final top = widget.mostPurchased.take(10).toList();
    final favOnly = widget.favorites
        .where((f) => !top.any((t) => t.id == f.id))
        .toList();

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: Padding(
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
            const SizedBox(height: 12),
            Text(
              'Modèles rapides',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontSize: 13),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ShoppingListTemplate.all.map((tpl) {
                final selected = _nameCtrl.text.trim().toLowerCase() ==
                        tpl.name.toLowerCase() &&
                    _kind == tpl.kind;
                return ActionChip(
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  label: Text(
                    '${tpl.emoji} ${tpl.name}',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  backgroundColor: selected
                      ? AppColors.fromHex(tpl.colorHex).withValues(alpha: 0.2)
                      : null,
                  side: selected
                      ? BorderSide(color: AppColors.fromHex(tpl.colorHex))
                      : null,
                  onPressed: () => _applyTemplate(tpl),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            SegmentedButton<ShoppingListKind>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: ShoppingListKind.shopping,
                  icon: Icon(Icons.shopping_cart_outlined, size: 17),
                  label: Text('Courses'),
                ),
                ButtonSegment(
                  value: ShoppingListKind.event,
                  icon: Icon(Icons.card_giftcard_rounded, size: 17),
                  label: Text('Événement / Cadeaux'),
                ),
              ],
              selected: {_kind},
              onSelectionChanged: (sel) => setState(() {
                _kind = sel.first;
                if (_kind.isEvent) {
                  _selectedIds.clear();
                } else {
                  _nameCtrl.text =
                      _nameWithPerson(_nameCtrl.text, _selectedPersonName, null);
                  _selectedPersonName = null;
                }
              }),
            ),
            if (_kind.isEvent) ...[
              const SizedBox(height: 12),
              Text(
                'Pour qui ? (ajouté au nom de la liste)',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in savedPeople)
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      avatar: Icon(
                        p.iconData,
                        size: 15,
                        color: AppColors.fromHex(p.colorHex),
                      ),
                      label: Text(p.name, style: const TextStyle(fontSize: 12)),
                      selected: _selectedPersonName?.toLowerCase() ==
                          p.name.toLowerCase(),
                      onSelected: (_) => _selectPerson(p.name),
                    ),
                  for (final s in suggestedPeople.take(6))
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      avatar: Icon(
                        ShoppingCategory.iconForName(s.iconName),
                        size: 15,
                        color: AppColors.fromHex(s.colorHex),
                      ),
                      label: Text(s.name, style: const TextStyle(fontSize: 12)),
                      onPressed: () {
                        controller.addCustomCategory(
                          name: s.name,
                          iconName: s.iconName,
                          colorHex: s.colorHex,
                          kind: CategoryKind.person,
                        );
                        _selectPerson(s.name);
                      },
                    ),
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: Icon(
                      Icons.person_add_alt_1_rounded,
                      size: 15,
                      color: cs.primary,
                    ),
                    label: const Text('+ Personne', style: TextStyle(fontSize: 12)),
                    onPressed: _addCustomPerson,
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              autofocus: false,
              decoration: InputDecoration(
                labelText: 'Nom de la liste',
                hintText: _kind.isEvent
                    ? 'Ex: Noël 2026, Anniversaire Lucas…'
                    : 'Ex: Courses semaine, Soirée raclette…',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _scheduledDate ?? DateTime.now(),
                        firstDate:
                            DateTime.now().subtract(const Duration(days: 30)),
                        lastDate: DateTime.now().add(const Duration(days: 730)),
                      );
                      if (picked != null) setState(() => _scheduledDate = picked);
                    },
                    icon: const Icon(Icons.event_outlined, size: 17),
                    label: Text(
                      _scheduledDate != null
                          ? 'Date : ${_scheduledDate!.day} ${_months[_scheduledDate!.month - 1]}'
                          : 'Date optionnelle',
                    ),
                  ),
                ),
                if (_scheduledDate != null) ...[
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'Retirer la date',
                    onPressed: () => setState(() => _scheduledDate = null),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.danger,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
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
            if (_kind.isEvent)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cs.primary.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.groups_rounded, size: 20, color: cs.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Dans cette liste, vous pourrez regrouper vos idées par Personne (Maman, Papa, Lucas…) avec le bouton « + Personne », sans mélanger vos rayons de courses.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: cs.onSurface.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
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
                    kind: _kind,
                    scheduledDate: _scheduledDate,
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
        ),
      ),
    );
  }
}
