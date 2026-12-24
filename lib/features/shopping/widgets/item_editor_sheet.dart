import 'package:flutter/material.dart';

import '../../../core/constants/app_units.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/category.dart';
import '../../../data/models/shopping_list_item.dart';
import '../../catalog/widgets/store_picker_widgets.dart';
import 'item_photo_widgets.dart';
import 'member_badge.dart';

/// Feuille d'édition complète d'un article (nom, quantité, unité, marque, prix, rayon, note).
class ItemEditorSheet extends StatefulWidget {
  const ItemEditorSheet({
    super.key,
    required this.item,
    required this.categories,
    required this.addedBy,
    this.knownStores = const [],
    required this.onSave,
    required this.onDelete,
  });

  final ShoppingListItem item;
  final List<ShoppingCategory> categories;
  final AppUser addedBy;
  final List<String> knownStores;
  final void Function({
    required String name,
    required String categoryId,
    required double quantity,
    required String unit,
    String? brand,
    double? unitPrice,
    String? store,
    String? photoUrl,
    bool? needsVote,
    String? note,
  }) onSave;
  final VoidCallback onDelete;

  @override
  State<ItemEditorSheet> createState() => _ItemEditorSheetState();
}

class _ItemEditorSheetState extends State<ItemEditorSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _brandCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _noteCtrl;
  late double _quantity;
  late String _unit;
  late String _categoryId;
  String? _store;
  String? _photoUrl;
  late bool _needsVote;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.item.name);
    _brandCtrl = TextEditingController(text: widget.item.brand ?? '');
    _priceCtrl = TextEditingController(
      text: widget.item.unitPrice != null
          ? widget.item.unitPrice!.toStringAsFixed(2).replaceAll('.', ',')
          : '',
    );
    _noteCtrl = TextEditingController(text: widget.item.note ?? '');
    _quantity = widget.item.quantity;
    _unit = widget.item.unit;
    _categoryId = widget.item.categoryId;
    _store = widget.item.store;
    _photoUrl = widget.item.photoUrl;
    _needsVote = widget.item.needsVote;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _brandCtrl.dispose();
    _priceCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final parsedPrice = AppUnits.parsePrice(_priceCtrl.text);
    final previewTotal = AppUnits.lineTotal(_quantity, _unit, parsedPrice);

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
            Row(
              children: [
                Text(
                  'Modifier l’article',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const Spacer(),
                MemberBadge(user: widget.addedBy),
                IconButton(
                  tooltip: 'Baisser / Fermer',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 26),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Nom du produit'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainer,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: cs.outline),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove_rounded),
                          onPressed: () {
                            final step = AppUnits.stepFor(_unit);
                            setState(() {
                              _quantity = (_quantity - step).clamp(step, 9999);
                            });
                          },
                        ),
                        Text(
                          AppUnits.formatQuantity(_quantity),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_rounded),
                          onPressed: () {
                            final step = AppUnits.stepFor(_unit);
                            setState(() => _quantity += step);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                DropdownButtonHideUnderline(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainer,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: cs.outline),
                    ),
                    child: DropdownButton<String>(
                      value: AppUnits.all.contains(_unit) ? _unit : 'pièce',
                      items: AppUnits.all
                          .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _unit = v);
                      },
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _brandCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Marque (optionnel)',
                      hintText: 'Ex: Panzani, Danone…',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _priceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: AppUnits.priceLabelForUnit(_unit),
                      hintText: 'Ex: 2,45',
                      suffixText: '€',
                    ),
                  ),
                ),
              ],
            ),
            if (previewTotal != null) ...[
              const SizedBox(height: 6),
              Text(
                'Sous-total estimé : ${AppUnits.formatPrice(previewTotal)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: cs.primary,
                ),
              ),
            ],
            const SizedBox(height: 14),
            StoreSelectorField(
              selectedStore: _store,
              knownStores: widget.knownStores,
              onChanged: (next) => setState(() => _store = next),
            ),
            const SizedBox(height: 14),
            ItemPhotoField(
              title: _nameCtrl.text,
              photoUrl: _photoUrl,
              onChanged: (next) => setState(() => _photoUrl = next),
            ),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Demander l’avis des membres',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Affiche les pouces 👍 / 👎 pour valider cet article',
                style: TextStyle(fontSize: 11.5),
              ),
              secondary: const Icon(Icons.thumbs_up_down_rounded, size: 20),
              value: _needsVote,
              onChanged: (v) => setState(() => _needsVote = v),
            ),
            const SizedBox(height: 10),
            Text('Rayon / Personne', style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.categories.map((cat) {
                final selected = cat.id == _categoryId;
                final color = AppColors.fromHex(cat.colorHex);
                return ChoiceChip(
                  avatar: Icon(cat.iconData, size: 15, color: color),
                  label: Text(cat.name),
                  selected: selected,
                  onSelected: (_) => setState(() => _categoryId = cat.id),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Note optionnelle',
                hintText: 'Ex: bio, bien mûrs…',
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onDelete();
                  },
                  icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
                  label: const Text(
                    'Supprimer',
                    style: TextStyle(color: AppColors.danger),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: AppColors.danger.withValues(alpha: 0.4)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      widget.onSave(
                        name: _nameCtrl.text,
                        categoryId: _categoryId,
                        quantity: _quantity,
                        unit: _unit,
                        brand: _brandCtrl.text,
                        unitPrice: AppUnits.parsePrice(_priceCtrl.text),
                        store: _store,
                        photoUrl: _photoUrl,
                        needsVote: _needsVote,
                        note: _noteCtrl.text,
                      );
                      Navigator.pop(context);
                    },
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Enregistrer'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
