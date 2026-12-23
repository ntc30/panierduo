import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/category.dart';

class CategoryEditorResult {
  const CategoryEditorResult({
    required this.name,
    required this.iconName,
    required this.colorHex,
    this.kind = CategoryKind.aisle,
    this.deleted = false,
  });

  final String name;
  final String iconName;
  final String colorHex;
  final CategoryKind kind;
  final bool deleted;
}

/// Feuille de création / modification / suppression d'une catégorie :
/// - Type : Rayon / Personne / Événement
/// - Aperçu en direct
/// - 51 icônes thématiques
/// - Palette rapide de 24 couleurs + sélecteur libre HSL + code hexadécimal
/// - Suppression avec confirmation et info de réaffectation des articles
class CategoryEditorSheet extends StatefulWidget {
  const CategoryEditorSheet({
    super.key,
    this.existing,
    this.initialKind = CategoryKind.aisle,
    this.canDelete = true,
    this.linkedProductCount = 0,
    this.linkedItemCount = 0,
    this.fallbackCategoryName,
  });

  final ShoppingCategory? existing;
  final CategoryKind initialKind;
  final bool canDelete;
  final int linkedProductCount;
  final int linkedItemCount;
  final String? fallbackCategoryName;

  static Future<CategoryEditorResult?> show(
    BuildContext context, {
    ShoppingCategory? existing,
    CategoryKind initialKind = CategoryKind.aisle,
    bool canDelete = true,
    int linkedProductCount = 0,
    int linkedItemCount = 0,
    String? fallbackCategoryName,
  }) {
    return showModalBottomSheet<CategoryEditorResult>(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      showDragHandle: false,
      builder: (_) => CategoryEditorSheet(
        existing: existing,
        initialKind: initialKind,
        canDelete: canDelete,
        linkedProductCount: linkedProductCount,
        linkedItemCount: linkedItemCount,
        fallbackCategoryName: fallbackCategoryName,
      ),
    );
  }

  /// Boîte de dialogue de confirmation de suppression réutilisable.
  static Future<bool> confirmDelete(
    BuildContext context, {
    required String categoryName,
    required int linkedProductCount,
    required int linkedItemCount,
    String? fallbackCategoryName,
  }) async {
    final details = <String>[];
    if (linkedProductCount > 0) {
      details.add(
        '$linkedProductCount article${linkedProductCount > 1 ? 's' : ''} du catalogue',
      );
    }
    if (linkedItemCount > 0) {
      details.add(
        '$linkedItemCount élément${linkedItemCount > 1 ? 's' : ''} dans vos listes',
      );
    }
    final fallbackLabel = fallbackCategoryName ?? 'le premier rayon restant';
    final message = details.isEmpty
        ? 'Ce rayon sera retiré de votre liste de rayons.'
        : '${details.join(' et ')} ${details.length > 1 || linkedProductCount > 1 || linkedItemCount > 1 ? 'seront déplacés' : 'sera déplacé'} vers « $fallbackLabel ».';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Supprimer « $categoryName » ?'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  @override
  State<CategoryEditorSheet> createState() => _CategoryEditorSheetState();
}

class _CategoryEditorSheetState extends State<CategoryEditorSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _hexCtrl;
  late String _selectedIcon;
  late String _selectedColorHex;
  late CategoryKind _selectedKind;
  bool _showCustomPalette = false;
  late HSLColor _hsl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _selectedKind = widget.existing?.kind ?? widget.initialKind;
    _selectedIcon = widget.existing?.iconName ??
        (_selectedKind == CategoryKind.person
            ? 'person'
            : (_selectedKind == CategoryKind.event ? 'card_giftcard' : 'shopping_bag'));
    _selectedColorHex =
        (widget.existing?.colorHex ?? ShoppingCategory.colorPalette.first)
            .toUpperCase();
    _hexCtrl = TextEditingController(text: _selectedColorHex);
    _hsl = HSLColor.fromColor(AppColors.fromHex(_selectedColorHex));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _hexCtrl.dispose();
    super.dispose();
  }

  void _setHex(String hex, {bool syncHsl = true, bool syncText = true}) {
    final normalized = hex.trim().toUpperCase().startsWith('#')
        ? hex.trim().toUpperCase()
        : '#${hex.trim().toUpperCase()}';
    if (!RegExp(r'^#[0-9A-F]{6}$').hasMatch(normalized)) return;
    setState(() {
      _selectedColorHex = normalized;
      if (syncHsl) {
        _hsl = HSLColor.fromColor(AppColors.fromHex(normalized));
      }
      if (syncText) {
        _hexCtrl.text = normalized;
      }
    });
  }

  void _setHsl(HSLColor next) {
    final hex = AppColors.toHex(next.toColor());
    setState(() {
      _hsl = next;
      _selectedColorHex = hex;
      _hexCtrl.text = hex;
    });
  }

  Future<void> _onDelete() async {
    final existing = widget.existing;
    if (existing == null) return;
    final confirmed = await CategoryEditorSheet.confirmDelete(
      context,
      categoryName: existing.name,
      linkedProductCount: widget.linkedProductCount,
      linkedItemCount: widget.linkedItemCount,
      fallbackCategoryName: widget.fallbackCategoryName,
    );
    if (!confirmed || !mounted) return;
    Navigator.pop(
      context,
      CategoryEditorResult(
        name: existing.name,
        iconName: existing.iconName,
        colorHex: existing.colorHex,
        kind: existing.kind,
        deleted: true,
      ),
    );
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(
      context,
      CategoryEditorResult(
        name: name,
        iconName: _selectedIcon,
        colorHex: _selectedColorHex,
        kind: _selectedKind,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isEditing = widget.existing != null;
    final previewColor = AppColors.fromHex(_selectedColorHex);
    final previewName = _nameCtrl.text.trim().isEmpty
        ? 'Nom (${_selectedKind.singularLabel.toLowerCase()})'
        : _nameCtrl.text.trim();

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 12,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // En-tête
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isEditing ? 'Modifier la catégorie' : 'Nouvelle catégorie',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fermer',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Sous-catégorie : Rayon / Personne / Événement
              SegmentedButton<CategoryKind>(
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                ),
                segments: CategoryKind.values
                    .map(
                      (k) => ButtonSegment<CategoryKind>(
                        value: k,
                        icon: Icon(k.icon, size: 16),
                        label: Text(k.singularLabel, style: const TextStyle(fontSize: 12)),
                      ),
                    )
                    .toList(),
                selected: {_selectedKind},
                onSelectionChanged: (sel) => setState(() {
                  _selectedKind = sel.first;
                  if (widget.existing == null) {
                    _selectedIcon = _selectedKind == CategoryKind.person
                        ? 'person'
                        : (_selectedKind == CategoryKind.event
                            ? 'card_giftcard'
                            : 'shopping_bag');
                  }
                }),
              ),
              const SizedBox(height: 12),

              // Aperçu en direct
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: previewColor.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(16),
                  border:
                      Border.all(color: previewColor.withValues(alpha: 0.45)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: previewColor.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        ShoppingCategory.iconForName(_selectedIcon),
                        color: previewColor,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        previewName,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: cs.surface.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _selectedColorHex,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface.withValues(alpha: 0.75),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Nom
              TextField(
                controller: _nameCtrl,
                autofocus: !isEditing,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Nom (${_selectedKind.singularLabel.toLowerCase()})',
                  hintText: _selectedKind == CategoryKind.person
                      ? 'Ex: Maman, Emma, Lucas…'
                      : (_selectedKind == CategoryKind.event
                          ? 'Ex: Noël, Anniversaire, Cadeaux…'
                          : 'Ex: Animalerie, Bébé, Bio, Cave à vins…'),
                ),
              ),
              const SizedBox(height: 16),

              // Icônes (43 icônes)
              Text(
                'Icône (${ShoppingCategory.iconOptions.length})',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontSize: 13.5),
              ),
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(maxHeight: 176),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: cs.surfaceContainer,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cs.outline.withValues(alpha: 0.55)),
                ),
                child: GridView.builder(
                  shrinkWrap: true,
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 48,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                  ),
                  itemCount: ShoppingCategory.iconOptions.length,
                  itemBuilder: (context, idx) {
                    final opt = ShoppingCategory.iconOptions[idx];
                    final selected = opt.name == _selectedIcon;
                    return Tooltip(
                      message: opt.label,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _selectedIcon = opt.name),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          decoration: BoxDecoration(
                            color: selected
                                ? previewColor.withValues(alpha: 0.22)
                                : cs.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected
                                  ? previewColor
                                  : cs.outline.withValues(alpha: 0.45),
                              width: selected ? 1.8 : 1,
                            ),
                          ),
                          child: Icon(
                            opt.icon,
                            size: 21,
                            color: selected
                                ? previewColor
                                : cs.onSurface.withValues(alpha: 0.72),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),

              // Couleur + palette libre
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Couleur',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontSize: 13.5),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _showCustomPalette = !_showCustomPalette),
                    icon: Icon(
                      _showCustomPalette
                          ? Icons.palette_rounded
                          : Icons.colorize_rounded,
                      size: 16,
                    ),
                    label: Text(
                      _showCustomPalette ? 'Masquer palette' : 'Palette libre',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ShoppingCategory.colorPalette.map((hex) {
                  final c = AppColors.fromHex(hex);
                  final selected = _selectedColorHex == hex.toUpperCase();
                  return GestureDetector(
                    onTap: () => _setHex(hex),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      width: 30,
                      height: 30,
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
                              size: 16,
                              color: c.computeLuminance() > 0.55
                                  ? Colors.black87
                                  : Colors.white,
                            )
                          : null,
                    ),
                  );
                }).toList(),
              ),

              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                child: !_showCustomPalette
                    ? const SizedBox.shrink()
                    : Container(
                        margin: const EdgeInsets.only(top: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainer,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: cs.outline.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Column(
                          children: [
                            _GradientHueSlider(
                              hue: _hsl.hue,
                              onChanged: (h) => _setHsl(_hsl.withHue(h)),
                            ),
                            const SizedBox(height: 8),
                            _ChannelSliderRow(
                              label: 'Sat.',
                              value: _hsl.saturation,
                              activeColor: previewColor,
                              onChanged: (s) => _setHsl(_hsl.withSaturation(s)),
                            ),
                            _ChannelSliderRow(
                              label: 'Lum.',
                              value: _hsl.lightness.clamp(0.15, 0.85),
                              min: 0.15,
                              max: 0.85,
                              activeColor: previewColor,
                              onChanged: (l) => _setHsl(_hsl.withLightness(l)),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _hexCtrl,
                              textCapitalization: TextCapitalization.characters,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'[#0-9a-fA-F]'),
                                ),
                                LengthLimitingTextInputFormatter(7),
                              ],
                              onChanged: (v) =>
                                  _setHex(v, syncText: false),
                              decoration: InputDecoration(
                                labelText: 'Code hexadécimal',
                                hintText: '#10B981',
                                isDense: true,
                                prefixIcon: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Container(
                                    width: 18,
                                    height: 18,
                                    decoration: BoxDecoration(
                                      color: previewColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: 18),

              // Actions
              Row(
                children: [
                  if (isEditing && widget.canDelete) ...[
                    OutlinedButton.icon(
                      onPressed: _onDelete,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.danger,
                        size: 19,
                      ),
                      label: const Text(
                        'Supprimer',
                        style: TextStyle(color: AppColors.danger),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: AppColors.danger.withValues(alpha: 0.45),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _nameCtrl.text.trim().isEmpty ? null : _save,
                      icon: Icon(
                        isEditing ? Icons.check_rounded : Icons.add_rounded,
                      ),
                      label: Text(
                        isEditing ? 'Enregistrer' : 'Créer le rayon',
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
            ],
          ),
        ),
      ),
    );
  }
}

class _GradientHueSlider extends StatelessWidget {
  const _GradientHueSlider({required this.hue, required this.onChanged});

  final double hue;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox(
          width: 44,
          child: Text('Teinte', style: TextStyle(fontSize: 12)),
        ),
        Expanded(
          child: SizedBox(
            height: 28,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  height: 12,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFFFF0000),
                        Color(0xFFFFFF00),
                        Color(0xFF00FF00),
                        Color(0xFF00FFFF),
                        Color(0xFF0000FF),
                        Color(0xFFFF00FF),
                        Color(0xFFFF0000),
                      ],
                    ),
                  ),
                ),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 12,
                    activeTrackColor: Colors.transparent,
                    inactiveTrackColor: Colors.transparent,
                    thumbColor: Colors.white,
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
                  ),
                  child: Slider(
                    value: hue.clamp(0, 360),
                    min: 0,
                    max: 360,
                    onChanged: onChanged,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChannelSliderRow extends StatelessWidget {
  const _ChannelSliderRow({
    required this.label,
    required this.value,
    required this.activeColor,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final Color activeColor;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 44,
          child: Text(label, style: const TextStyle(fontSize: 12)),
        ),
        Expanded(
          child: SizedBox(
            height: 28,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 5,
                activeTrackColor: activeColor,
                thumbColor: activeColor,
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 13),
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
              ),
              child: Slider(
                value: value.clamp(min, max),
                min: min,
                max: max,
                onChanged: onChanged,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
