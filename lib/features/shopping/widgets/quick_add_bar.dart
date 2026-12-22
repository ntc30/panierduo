import 'package:flutter/material.dart';

import '../../../core/constants/app_units.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/category.dart';
import '../../../data/models/product.dart';

/// Barre d'ajout ultra-rapide ancrée en bas avec autocomplétion et réglage quantité/unité.
class QuickAddBar extends StatefulWidget {
  const QuickAddBar({
    super.key,
    required this.products,
    required this.categoryById,
    required this.onAdd,
  });

  final List<Product> products;
  final ShoppingCategory Function(String id) categoryById;
  final void Function({
    required String name,
    String? productId,
    String? categoryId,
    required double quantity,
    required String unit,
    String? note,
  }) onAdd;

  @override
  State<QuickAddBar> createState() => _QuickAddBarState();
}

class _QuickAddBarState extends State<QuickAddBar> {
  final _textController = TextEditingController();
  final _focusNode = FocusNode();
  double _quantity = 1;
  String _unit = 'pièce';
  String _query = '';
  bool _showOptions = false;

  @override
  void dispose() {
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  List<Product> get _suggestions {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return widget.products
        .where((p) => p.name.toLowerCase().contains(q))
        .take(5)
        .toList();
  }

  void _submit() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    widget.onAdd(
      name: text,
      quantity: _quantity,
      unit: _unit,
    );
    _textController.clear();
    setState(() {
      _query = '';
      _quantity = 1;
      _unit = 'pièce';
      _showOptions = false;
    });
  }

  void _pickSuggestion(Product p) {
    widget.onAdd(
      name: p.name,
      productId: p.id,
      categoryId: p.defaultCategoryId,
      quantity: _showOptions ? _quantity : p.defaultQuantity,
      unit: _showOptions ? _unit : p.defaultUnit,
    );
    _textController.clear();
    setState(() {
      _query = '';
      _quantity = 1;
      _unit = 'pièce';
      _showOptions = false;
    });
    _focusNode.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final suggestions = _suggestions;

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(top: BorderSide(color: cs.outline.withValues(alpha: 0.8))),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Autocomplétion rapide
          if (suggestions.isNotEmpty) ...[
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: suggestions.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final p = suggestions[index];
                  final cat = widget.categoryById(p.defaultCategoryId);
                  final color = AppColors.fromHex(cat.colorHex);
                  return ActionChip(
                    avatar: Icon(cat.iconData, size: 15, color: color),
                    label: Text(
                      '${p.name} (${AppUnits.formatQuantity(p.defaultQuantity)} ${p.defaultUnit})',
                      style: const TextStyle(fontSize: 12),
                    ),
                    onPressed: () => _pickSuggestion(p),
                    visualDensity: VisualDensity.compact,
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
          ],
          // Réglage rapide quantité / unité
          if (_showOptions) ...[
            Row(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: cs.surfaceContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.remove_rounded, size: 18),
                        onPressed: () {
                          final step = AppUnits.stepFor(_unit);
                          setState(() {
                            _quantity = (_quantity - step).clamp(step, 9999);
                          });
                        },
                      ),
                      Text(
                        AppUnits.formatQuantity(_quantity),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        onPressed: () {
                          final step = AppUnits.stepFor(_unit);
                          setState(() => _quantity += step);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: AppUnits.all.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 6),
                      itemBuilder: (context, index) {
                        final unit = AppUnits.all[index];
                        final selected = unit == _unit;
                        return ChoiceChip(
                          label: Text(unit, style: const TextStyle(fontSize: 12)),
                          selected: selected,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => setState(() {
                            _unit = unit;
                            _quantity = unit == 'g' || unit == 'cL' ? 250 : 1;
                          }),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          // Champ principal + bouton Ajouter
          Row(
            children: [
              IconButton.filledTonal(
                onPressed: () => setState(() => _showOptions = !_showOptions),
                tooltip: 'Quantité et unité',
                icon: Icon(
                  _showOptions ? Icons.tune_rounded : Icons.scale_rounded,
                  size: 19,
                ),
                style: IconButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _textController,
                  focusNode: _focusNode,
                  textInputAction: TextInputAction.done,
                  onChanged: (v) => setState(() => _query = v),
                  onSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(
                    hintText: 'Ajouter un article (ex: Tomates, Lait…)',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _query.trim().isEmpty ? null : _submit,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: const Icon(Icons.add_rounded, size: 22),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
