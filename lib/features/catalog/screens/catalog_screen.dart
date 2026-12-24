import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_units.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/category.dart';
import '../../../data/models/product.dart';
import '../../../data/seed/common_articles.dart';
import '../../shopping/state/shopping_controller.dart';
import '../../shopping/widgets/item_photo_widgets.dart';
import '../widgets/category_editor_sheet.dart';
import '../widgets/category_section_header.dart';
import '../widgets/store_picker_widgets.dart';

/// Feuille de création / édition d'un article du catalogue
/// (Nom + Catégorie + Unité + Marque + Prix optionnels + Favori — zéro quantité).
class ArticleCreatorSheet extends ConsumerStatefulWidget {
  const ArticleCreatorSheet({
    super.key,
    this.existing,
    this.initialName,
    this.isEventContext = false,
    this.initialCategoryId,
    this.onSaved,
  });

  final Product? existing;
  final String? initialName;
  final bool isEventContext;
  final String? initialCategoryId;
  final ValueChanged<Product>? onSaved;

  @override
  ConsumerState<ArticleCreatorSheet> createState() =>
      _ArticleCreatorSheetState();
}

class _ArticleCreatorSheetState extends ConsumerState<ArticleCreatorSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _brandCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _emojiCtrl;
  late String _categoryId;
  late String _unit;
  late bool _isFavorite;
  String? _store;
  String? _photoUrl;
  bool _userPickedCategory = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(shoppingControllerProvider);
    final initial = widget.existing?.name ?? widget.initialName ?? '';
    _nameCtrl = TextEditingController(text: initial);
    _brandCtrl = TextEditingController(text: widget.existing?.brand ?? '');
    _priceCtrl = TextEditingController(
      text: widget.existing?.defaultPrice != null
          ? widget.existing!.defaultPrice!.toStringAsFixed(2).replaceAll('.', ',')
          : '',
    );
    _emojiCtrl = TextEditingController(text: widget.existing?.iconEmoji ?? '');
    _unit = widget.existing?.defaultUnit ?? 'pièce';
    _isFavorite = widget.existing?.isFavorite ?? false;
    _store = widget.existing?.defaultStore;
    _photoUrl = widget.existing?.photoUrl;

    final availableCats = state.sortedCategories
        .where((c) => widget.isEventContext
            ? c.kind == CategoryKind.person
            : c.kind == CategoryKind.aisle)
        .toList();
    final fallbackPool = availableCats.isNotEmpty ? availableCats : state.sortedCategories;

    if (widget.existing != null) {
      _categoryId = widget.existing!.defaultCategoryId;
      _userPickedCategory = true;
    } else if (widget.initialCategoryId != null &&
        widget.initialCategoryId!.isNotEmpty) {
      _categoryId = widget.initialCategoryId!;
      _userPickedCategory = true;
    } else if (!widget.isEventContext && initial.trim().isNotEmpty) {
      _categoryId = ref
          .read(shoppingControllerProvider.notifier)
          .inferCategoryId(initial);
    } else {
      _categoryId = fallbackPool.isNotEmpty ? fallbackPool.first.id : '';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _brandCtrl.dispose();
    _priceCtrl.dispose();
    _emojiCtrl.dispose();
    super.dispose();
  }

  void _onNameChanged(String value) {
    if (!_userPickedCategory && value.trim().length >= 3) {
      final guessed =
          ref.read(shoppingControllerProvider.notifier).inferCategoryId(value);
      if (guessed != _categoryId) {
        setState(() => _categoryId = guessed);
      }
    } else {
      setState(() {});
    }
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty || _categoryId.isEmpty) return;
    final brand = _brandCtrl.text.trim();
    final price = AppUnits.parsePrice(_priceCtrl.text);
    final emoji = _emojiCtrl.text.trim();
    final controller = ref.read(shoppingControllerProvider.notifier);

    if (widget.existing != null) {
      controller.updateCatalogProduct(
        productId: widget.existing!.id,
        name: name,
        categoryId: _categoryId,
        defaultUnit: _unit,
        brand: brand,
        defaultPrice: price,
        defaultStore: _store,
        photoUrl: _photoUrl,
        iconEmoji: emoji,
        updateIconEmoji: true,
        isFavorite: _isFavorite,
      );
      widget.onSaved?.call(
        widget.existing!.copyWith(
          name: name,
          defaultCategoryId: _categoryId,
          defaultUnit: _unit,
          brand: brand.isEmpty ? null : brand,
          clearBrand: brand.isEmpty,
          defaultPrice: price,
          clearPrice: price == null,
          defaultStore: (_store == null || _store!.isEmpty) ? null : _store,
          clearStore: _store == null || _store!.isEmpty,
          photoUrl: _photoUrl,
          clearPhoto: _photoUrl == null,
          iconEmoji: emoji.isEmpty ? null : emoji,
          clearIconEmoji: emoji.isEmpty,
          isFavorite: _isFavorite,
        ),
      );
    } else {
      final created = controller.createCatalogProduct(
        name: name,
        categoryId: _categoryId,
        defaultUnit: _unit,
        brand: brand,
        defaultPrice: price,
        defaultStore: _store,
        photoUrl: _photoUrl,
        iconEmoji: emoji,
        isFavorite: _isFavorite,
      );
      if (created != null) widget.onSaved?.call(created);
    }

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(shoppingControllerProvider);
    final categories = state.sortedCategories;
    final cs = Theme.of(context).colorScheme;
    final isEditing = widget.existing != null;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 14,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isEditing ? 'Modifier l’article' : 'Nouvel article',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Baisser / Fermer',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 26),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _nameCtrl,
                      autofocus: !isEditing,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      onChanged: _onNameChanged,
                      decoration: const InputDecoration(
                        labelText: 'Nom de l’article',
                        hintText: 'Ex: Tomates cerises, Lait d’avoine…',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      SizedBox(
                        width: 62,
                        child: TextField(
                          controller: _emojiCtrl,
                          textAlign: TextAlign.center,
                          onChanged: (_) => setState(() {}),
                          style: const TextStyle(fontSize: 22),
                          decoration: const InputDecoration(
                            labelText: 'Icône',
                            hintText: '🛒',
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                      if (_emojiCtrl.text.isNotEmpty)
                        Positioned(
                          top: -6,
                          right: -6,
                          child: InkWell(
                            onTap: () => setState(() => _emojiCtrl.clear()),
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                color: cs.surfaceContainerHigh,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: cs.outline.withValues(alpha: 0.7),
                                ),
                              ),
                              child: const Icon(Icons.close_rounded, size: 12),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                widget.isEventContext ? 'Personne' : 'Rayon',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 13.5),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: categories
                    .where((c) =>
                        c.id == _categoryId ||
                        (widget.isEventContext
                            ? c.kind == CategoryKind.person
                            : c.kind == CategoryKind.aisle))
                    .map((cat) {
                  final selected = cat.id == _categoryId;
                  final color = AppColors.fromHex(cat.colorHex);
                  return ChoiceChip(
                    avatar: Icon(
                      cat.iconData,
                      size: 15,
                      color: selected ? cs.onPrimary : color,
                    ),
                    label: Text(cat.name),
                    selected: selected,
                    selectedColor: cs.primary,
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? cs.onPrimary : cs.onSurface,
                    ),
                    onSelected: (_) => setState(() {
                      _categoryId = cat.id;
                      _userPickedCategory = true;
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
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
                      decoration: InputDecoration(
                        labelText: AppUnits.priceLabelForUnit(_unit),
                        hintText: 'Ex: 2,45',
                        suffixText: '€',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Unité habituelle (optionnel)',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 13.5),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: AppUnits.all.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (_, i) {
                    final u = AppUnits.all[i];
                    return ChoiceChip(
                      label: Text(u, style: const TextStyle(fontSize: 12.5)),
                      selected: u == _unit,
                      onSelected: (_) => setState(() => _unit = u),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              StoreSelectorField(
                selectedStore: _store,
                knownStores: state.knownStores,
                onChanged: (next) => setState(() => _store = next),
              ),
              const SizedBox(height: 10),
              ItemPhotoField(
                title: _nameCtrl.text,
                photoUrl: _photoUrl,
                onChanged: (next) => setState(() => _photoUrl = next),
              ),
              const SizedBox(height: 6),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Marquer en favori',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                secondary: Icon(
                  _isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                  color: _isFavorite
                      ? AppColors.warning
                      : cs.onSurface.withValues(alpha: 0.5),
                ),
                value: _isFavorite,
                onChanged: (v) => setState(() => _isFavorite = v),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (isEditing) ...[
                    OutlinedButton.icon(
                      onPressed: () async {
                        final existing = widget.existing!;
                        final s = ref.read(shoppingControllerProvider);
                        final lower = existing.name.trim().toLowerCase();
                        final count = s.snapshot.items
                            .where((i) =>
                                i.productId == existing.id ||
                                (i.productId == null &&
                                    i.name.trim().toLowerCase() == lower))
                            .length;
                        if (count > 0) {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: Text('Supprimer « ${existing.name} » ?'),
                              content: Text(
                                'Cet article sera aussi retiré de vos listes ($count occurrence${count > 1 ? 's' : ''}).',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const Text('Annuler'),
                                ),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.danger,
                                  ),
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Supprimer'),
                                ),
                              ],
                            ),
                          );
                          if (ok != true || !context.mounted) return;
                        }
                        ref
                            .read(shoppingControllerProvider.notifier)
                            .deleteCatalogProduct(existing.id);
                        Navigator.pop(context);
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
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _nameCtrl.text.trim().isEmpty ? null : _save,
                      icon: Icon(isEditing ? Icons.check_rounded : Icons.add_rounded),
                      label: Text(isEditing ? 'Enregistrer' : 'Ajouter aux articles'),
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
      ),
    );
  }
}

/// Menu dédié "Articles" :
/// - Mes articles (avec marque & prix optionnels, sans quantité)
/// - Suggestions (liste prédéfinie d'articles courants à basculer en 1 tap)
/// - Ordre rayons (drag & drop selon son magasin)
class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(length: 3, vsync: this);
  String _search = '';
  String _filterCategoryId = 'all';
  String _suggestionsSearch = '';
  String _suggestionsCategoryId = 'all';
  final Set<String> _collapsedCatalogCats = {};
  final Set<String> _collapsedSuggestionsCats = {};

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _openArticleSheet({Product? existing}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: true,
      showDragHandle: true,
      builder: (_) => ArticleCreatorSheet(existing: existing),
    );
  }

  Future<void> _openCategorySheet({ShoppingCategory? existing}) async {
    final state = ref.read(shoppingControllerProvider);
    final controller = ref.read(shoppingControllerProvider.notifier);
    final sorted = state.sortedCategories;
    final canDelete = existing != null && sorted.length > 1;

    final remaining = existing == null
        ? sorted
        : sorted.where((c) => c.id != existing.id).toList();
    final fallback = remaining.isEmpty
        ? null
        : remaining.firstWhere(
            (c) => c.name.toLowerCase().contains('épicerie'),
            orElse: () => remaining.first,
          );
    final productCount = existing == null
        ? 0
        : state.snapshot.products
            .where((p) => p.defaultCategoryId == existing.id)
            .length;
    final itemCount = existing == null
        ? 0
        : state.snapshot.items
            .where((i) => i.categoryId == existing.id)
            .length;

    final result = await CategoryEditorSheet.show(
      context,
      existing: existing,
      initialKind: CategoryKind.aisle,
      canDelete: canDelete,
      linkedProductCount: productCount,
      linkedItemCount: itemCount,
      fallbackCategoryName: fallback?.name,
    );
    if (result == null) return;

    if (result.deleted && existing != null) {
      controller.deleteCategory(existing.id);
    } else if (existing != null) {
      controller.updateCategory(
        categoryId: existing.id,
        name: result.name,
        iconName: result.iconName,
        colorHex: result.colorHex,
        kind: result.kind,
      );
    } else {
      controller.addCustomCategory(
        name: result.name,
        iconName: result.iconName,
        colorHex: result.colorHex,
        kind: result.kind,
      );
    }
  }

  void _openCategorySuggestionsSheet() {
    final controller = ref.read(shoppingControllerProvider.notifier);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Consumer(
        builder: (ctx, sheetRef, _) {
          final existingNames = sheetRef
              .watch(shoppingControllerProvider)
              .snapshot
              .categories
              .map((c) => c.name.trim().toLowerCase())
              .toSet();
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            maxChildSize: 0.92,
            minChildSize: 0.45,
            builder: (ctx, scrollCtrl) => ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                Text(
                  'Suggestions de rayons',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  'Ajoutez des rayons supplémentaires en 1 tap. Pour Noël, Anniversaire et Cadeaux, créez une liste « Événement » dans Mes listes.',
                  style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(fontSize: 12.5),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ShoppingCategory.suggestions
                      .where((s) => s.kind == CategoryKind.aisle)
                      .map((s) {
                        final added = existingNames.contains(s.name.toLowerCase());
                        final color = AppColors.fromHex(s.colorHex);
                        return ActionChip(
                          avatar: Icon(
                            added
                                ? Icons.check_circle_rounded
                                : ShoppingCategory.iconForName(s.iconName),
                            size: 16,
                            color: added ? Theme.of(ctx).colorScheme.primary : color,
                          ),
                          label: Text(s.name),
                          backgroundColor: added
                              ? Theme.of(ctx).colorScheme.primaryContainer.withValues(alpha: 0.5)
                              : null,
                          onPressed: added
                              ? null
                              : () => controller.addCustomCategory(
                                    name: s.name,
                                    iconName: s.iconName,
                                    colorHex: s.colorHex,
                                    kind: CategoryKind.aisle,
                                  ),
                        );
                      })
                      .toList(),
                ),
                const SizedBox(height: 16),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmAndDeleteCategory(ShoppingCategory cat) async {
    final state = ref.read(shoppingControllerProvider);
    final sorted = state.sortedCategories;
    if (sorted.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Il faut conserver au moins un rayon.')),
      );
      return;
    }
    final remaining = sorted.where((c) => c.id != cat.id).toList();
    final fallback = remaining.firstWhere(
      (c) => c.name.toLowerCase().contains('épicerie'),
      orElse: () => remaining.first,
    );
    final productCount = state.snapshot.products
        .where((p) => p.defaultCategoryId == cat.id)
        .length;
    final itemCount = state.snapshot.items
        .where((i) => i.categoryId == cat.id)
        .length;
    final ok = await CategoryEditorSheet.confirmDelete(
      context,
      categoryName: cat.name,
      linkedProductCount: productCount,
      linkedItemCount: itemCount,
      fallbackCategoryName: fallback.name,
    );
    if (ok) {
      ref.read(shoppingControllerProvider.notifier).deleteCategory(cat.id);
    }
  }

  static String _sortKey(String input) {
    return input
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[àâä]'), 'a')
        .replaceAll(RegExp(r'[éèêë]'), 'e')
        .replaceAll(RegExp(r'[îï]'), 'i')
        .replaceAll(RegExp(r'[ôö]'), 'o')
        .replaceAll(RegExp(r'[ùûü]'), 'u')
        .replaceAll('ç', 'c')
        .replaceAll('œ', 'oe');
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(shoppingControllerProvider);
    final controller = ref.read(shoppingControllerProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final allCategories = state.sortedCategories;
    final usedProductCatIds =
        state.snapshot.products.map((p) => p.defaultCategoryId).toSet();
    final categories = allCategories
        .where((c) =>
            c.kind == CategoryKind.aisle || usedProductCatIds.contains(c.id))
        .toList();
    final existingNames = state.snapshot.products
        .map((p) => p.name.toLowerCase())
        .toSet();

    final filteredProducts = state.snapshot.products.where((p) {
      if (_filterCategoryId != 'all' && p.defaultCategoryId != _filterCategoryId) {
        return false;
      }
      if (_search.trim().isEmpty) return true;
      final q = _search.trim().toLowerCase();
      return p.name.toLowerCase().contains(q) ||
          (p.brand?.toLowerCase().contains(q) ?? false);
    }).toList()
      ..sort((a, b) => _sortKey(a.name).compareTo(_sortKey(b.name)));

    final filteredTemplates = CommonArticlesLibrary.all.where((t) {
      if (_suggestionsCategoryId != 'all') {
        final catId = controller.categoryIdForKeyword(t.categoryKeyword);
        if (catId != _suggestionsCategoryId) return false;
      }
      if (_suggestionsSearch.trim().isEmpty) return true;
      return t.name.toLowerCase().contains(_suggestionsSearch.trim().toLowerCase());
    }).toList()
      ..sort((a, b) => _sortKey(a.name).compareTo(_sortKey(b.name)));

    final missingInFilter = filteredTemplates
        .where((t) => !existingNames.contains(t.name.toLowerCase()))
        .toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Articles'),
        actions: [
          IconButton(
            tooltip: 'Ajouter un magasin (Pharmacie, Leclerc…)',
            icon: const Icon(Icons.storefront_outlined, size: 22),
            onPressed: () async {
              final created = await showAddStoreDialog(context);
              if (created != null && context.mounted) {
                await ref.read(customStoresProvider.notifier).addStore(created);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Magasin « $created » prêt à utiliser sur vos articles !'),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              }
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.inventory_2_outlined, size: 17), text: 'Mes articles'),
            Tab(icon: Icon(Icons.checklist_rounded, size: 17), text: 'Suggestions'),
            Tab(icon: Icon(Icons.view_list_rounded, size: 17), text: 'Rayons'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openArticleSheet(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nouvel article'),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Onglet 1 : Mes articles (avec marque & prix optionnels)
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                child: TextField(
                  onChanged: (v) => setState(() => _search = v),
                  decoration: const InputDecoration(
                    hintText: 'Rechercher un article ou une marque…',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                  ),
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  scrollDirection: Axis.horizontal,
                  children: [
                    ChoiceChip(
                      label: Text('Tous (${state.snapshot.products.length})', style: const TextStyle(fontSize: 12)),
                      selected: _filterCategoryId == 'all',
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _filterCategoryId = 'all'),
                    ),
                    for (final cat in categories)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          avatar: Icon(cat.iconData, size: 14, color: AppColors.fromHex(cat.colorHex)),
                          label: Text(cat.name, style: const TextStyle(fontSize: 12)),
                          selected: _filterCategoryId == cat.id,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => setState(() => _filterCategoryId = cat.id),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: filteredProducts.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.inventory_2_outlined, size: 42, color: cs.onSurface.withValues(alpha: 0.35)),
                              const SizedBox(height: 10),
                              Text(
                                'Aucun article ici',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Créez vos articles ou activez des articles courants depuis l’onglet Suggestions.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12.5),
                              ),
                              const SizedBox(height: 12),
                              FilledButton.tonalIcon(
                                onPressed: () => _tabController.animateTo(1),
                                icon: const Icon(Icons.checklist_rounded, size: 18),
                                label: const Text('Voir les Suggestions'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : Builder(
                        builder: (context) {
                          final grouped = <String, List<Product>>{};
                          for (final p in filteredProducts) {
                            grouped
                                .putIfAbsent(p.defaultCategoryId, () => [])
                                .add(p);
                          }
                          final orderedCats = categories
                              .where((c) => (grouped[c.id]?.isNotEmpty ?? false))
                              .toList();
                          final allCollapsed = orderedCats.isNotEmpty &&
                              orderedCats.every(
                                (c) => _collapsedCatalogCats.contains(c.id),
                              );

                          return ListView(
                            padding: const EdgeInsets.fromLTRB(16, 2, 16, 96),
                            children: [
                              if (orderedCats.length > 1)
                                CollapseAllSectionsRow(
                                  allCollapsed: allCollapsed,
                                  onToggleAll: () => setState(() {
                                    if (allCollapsed) {
                                      _collapsedCatalogCats.removeAll(
                                        orderedCats.map((c) => c.id),
                                      );
                                    } else {
                                      _collapsedCatalogCats.addAll(
                                        orderedCats.map((c) => c.id),
                                      );
                                    }
                                  }),
                                ),
                              for (final cat in orderedCats) ...[
                                CategorySectionHeader(
                                  category: cat,
                                  count: grouped[cat.id]!.length,
                                  isCollapsed:
                                      _collapsedCatalogCats.contains(cat.id),
                                  onToggle: () => setState(() {
                                    if (_collapsedCatalogCats.contains(cat.id)) {
                                      _collapsedCatalogCats.remove(cat.id);
                                    } else {
                                      _collapsedCatalogCats.add(cat.id);
                                    }
                                  }),
                                ),
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                  alignment: Alignment.topCenter,
                                  child: _collapsedCatalogCats.contains(cat.id)
                                      ? const SizedBox.shrink()
                                      : Column(
                                          children: [
                                            for (final product in grouped[cat.id]!)
                                  Builder(
                                    builder: (context) {
                                      final color = AppColors.fromHex(cat.colorHex);
                                      final parts = <String>[
                                        if (product.brand != null &&
                                            product.brand!.isNotEmpty)
                                          product.brand!,
                                        product.defaultUnit,
                                      ];

                                      return Padding(
                                        padding: const EdgeInsets.only(bottom: 8),
                                        child: Material(
                                          color: cs.surface,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(16),
                                            side: BorderSide(
                                              color: cs.outline.withValues(alpha: 0.7),
                                            ),
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          child: InkWell(
                                            onTap: () =>
                                                _openArticleSheet(existing: product),
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 12,
                                                vertical: 10,
                                              ),
                                              child: Row(
                                                children: [
                                                  Container(
                                                    width: 40,
                                                    height: 40,
                                                    decoration: BoxDecoration(
                                                      color: color.withValues(alpha: 0.16),
                                                      borderRadius:
                                                          BorderRadius.circular(12),
                                                    ),
                                                    clipBehavior: Clip.antiAlias,
                                                    child: product.photoUrl != null &&
                                                            product.photoUrl!.isNotEmpty
                                                        ? GestureDetector(
                                                            onTap: () => showItemPhotoViewer(
                                                              context,
                                                              title: product.name,
                                                              photoUrl: product.photoUrl!,
                                                            ),
                                                            child: ItemPhotoImage(
                                                              photoUrl: product.photoUrl!,
                                                            ),
                                                          )
                                                        : (product.iconEmoji != null &&
                                                                product.iconEmoji!.isNotEmpty
                                                            ? Center(
                                                                child: Text(
                                                                  product.iconEmoji!,
                                                                  style: const TextStyle(
                                                                    fontSize: 20,
                                                                  ),
                                                                ),
                                                              )
                                                            : Icon(
                                                                cat.iconData,
                                                                size: 20,
                                                                color: color,
                                                              )),
                                                  ),
                                                  const SizedBox(width: 12),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment.start,
                                                      children: [
                                                        Text(
                                                          product.name,
                                                          style: const TextStyle(
                                                            fontSize: 15,
                                                            fontWeight: FontWeight.w600,
                                                          ),
                                                        ),
                                                        const SizedBox(height: 2),
                                                        Text(
                                                          parts.join(' • '),
                                                          style: TextStyle(
                                                            fontSize: 11.5,
                                                            color: cs.onSurface
                                                                .withValues(alpha: 0.6),
                                                          ),
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                        ),
                                                        if (product.defaultStore != null &&
                                                            product.defaultStore!.isNotEmpty) ...[
                                                          const SizedBox(height: 4),
                                                          Container(
                                                            padding: const EdgeInsets.symmetric(
                                                              horizontal: 7,
                                                              vertical: 2,
                                                            ),
                                                            decoration: BoxDecoration(
                                                              color: cs.primaryContainer
                                                                  .withValues(alpha: 0.55),
                                                              borderRadius:
                                                                  BorderRadius.circular(7),
                                                            ),
                                                            child: Row(
                                                              mainAxisSize: MainAxisSize.min,
                                                              children: [
                                                                Icon(
                                                                  StoreDirectory.iconForStore(
                                                                    product.defaultStore!,
                                                                  ),
                                                                  size: 11.5,
                                                                  color: cs.primary,
                                                                ),
                                                                const SizedBox(width: 4),
                                                                Text(
                                                                  product.defaultStore!,
                                                                  style: TextStyle(
                                                                    fontSize: 10.5,
                                                                    fontWeight: FontWeight.w700,
                                                                    color: cs.primary,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                  ),
                                                  if (product.defaultPrice != null) ...[
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 4,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: cs.primaryContainer
                                                            .withValues(alpha: 0.6),
                                                        borderRadius:
                                                            BorderRadius.circular(8),
                                                      ),
                                                      child: Text(
                                                        AppUnits.formatPrice(
                                                          product.defaultPrice!,
                                                        ),
                                                        style: TextStyle(
                                                          fontSize: 11.5,
                                                          fontWeight: FontWeight.w700,
                                                          color: cs.onPrimaryContainer,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 4),
                                                  ],
                                                  IconButton(
                                                    tooltip: 'Favori',
                                                    icon: Icon(
                                                      product.isFavorite
                                                          ? Icons.star_rounded
                                                          : Icons.star_border_rounded,
                                                      color: product.isFavorite
                                                          ? AppColors.warning
                                                          : cs.onSurface
                                                              .withValues(alpha: 0.45),
                                                    ),
                                                    onPressed: () => controller
                                                        .toggleFavoriteProduct(product.id),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                          ],
                                        ),
                                ),
                              ],
                            ],
                          );
                        },
                      ),
              ),
            ],
          ),

          // Onglet 2 : Liste prédéfinie d'articles courants à basculer en 1 tap
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                child: TextField(
                  onChanged: (v) => setState(() => _suggestionsSearch = v),
                  decoration: const InputDecoration(
                    hintText: 'Filtrer les articles courants…',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                  ),
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  scrollDirection: Axis.horizontal,
                  children: [
                    ChoiceChip(
                      label: Text('Tous (${CommonArticlesLibrary.all.length})', style: const TextStyle(fontSize: 12)),
                      selected: _suggestionsCategoryId == 'all',
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _suggestionsCategoryId = 'all'),
                    ),
                    for (final cat in categories)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          avatar: Icon(cat.iconData, size: 14, color: AppColors.fromHex(cat.colorHex)),
                          label: Text(cat.name, style: const TextStyle(fontSize: 12)),
                          selected: _suggestionsCategoryId == cat.id,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => setState(() => _suggestionsCategoryId = cat.id),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Activez un article pour l’ajouter à « Mes articles ».',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
                      ),
                    ),
                    if (missingInFilter.isNotEmpty)
                      TextButton.icon(
                        onPressed: () => controller.addCommonArticlesBatch(missingInFilter),
                        icon: const Icon(Icons.done_all_rounded, size: 17),
                        label: Text('Tout (+${missingInFilter.length})'),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Builder(
                  builder: (context) {
                    final grouped = <String, List<CommonArticleTemplate>>{};
                    for (final tpl in filteredTemplates) {
                      final catId =
                          controller.categoryIdForKeyword(tpl.categoryKeyword);
                      grouped.putIfAbsent(catId, () => []).add(tpl);
                    }
                    final orderedCats = categories
                        .where((c) => (grouped[c.id]?.isNotEmpty ?? false))
                        .toList();
                    final allCollapsed = orderedCats.isNotEmpty &&
                        orderedCats.every(
                          (c) => _collapsedSuggestionsCats.contains(c.id),
                        );

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                      children: [
                        if (orderedCats.length > 1)
                          CollapseAllSectionsRow(
                            allCollapsed: allCollapsed,
                            onToggleAll: () => setState(() {
                              if (allCollapsed) {
                                _collapsedSuggestionsCats.removeAll(
                                  orderedCats.map((c) => c.id),
                                );
                              } else {
                                _collapsedSuggestionsCats.addAll(
                                  orderedCats.map((c) => c.id),
                                );
                              }
                            }),
                          ),
                        for (final cat in orderedCats) ...[
                          CategorySectionHeader(
                            category: cat,
                            count: grouped[cat.id]!.length,
                            isCollapsed:
                                _collapsedSuggestionsCats.contains(cat.id),
                            onToggle: () => setState(() {
                              if (_collapsedSuggestionsCats.contains(cat.id)) {
                                _collapsedSuggestionsCats.remove(cat.id);
                              } else {
                                _collapsedSuggestionsCats.add(cat.id);
                              }
                            }),
                          ),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment.topCenter,
                            child: _collapsedSuggestionsCats.contains(cat.id)
                                ? const SizedBox.shrink()
                                : Column(
                                    children: [
                                      for (final tpl in grouped[cat.id]!)
                            Builder(
                              builder: (context) {
                                final color = AppColors.fromHex(cat.colorHex);
                                final isAdded =
                                    existingNames.contains(tpl.name.toLowerCase());

                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Material(
                                    color: isAdded
                                        ? cs.primaryContainer.withValues(alpha: 0.4)
                                        : cs.surface,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      side: BorderSide(
                                        color: isAdded
                                            ? cs.primary.withValues(alpha: 0.5)
                                            : cs.outline.withValues(alpha: 0.65),
                                      ),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: () =>
                                          controller.toggleCommonArticle(tpl),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 34,
                                              height: 34,
                                              decoration: BoxDecoration(
                                                color: color.withValues(alpha: 0.16),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Icon(
                                                cat.iconData,
                                                size: 17,
                                                color: color,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    tpl.name,
                                                    style: const TextStyle(
                                                      fontSize: 14.5,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                  Text(
                                                    tpl.defaultUnit,
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      color: cs.onSurface
                                                          .withValues(alpha: 0.6),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Switch.adaptive(
                                              value: isAdded,
                                              onChanged: (_) =>
                                                  controller.toggleCommonArticle(tpl),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                                    ],
                                  ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ],
          ),

          // Onglet 3 : Rayons du magasin (ordre personnalisable + suggestions de rayons)
          Builder(
            builder: (context) {
              final visibleCategories = categories
                  .where((c) => c.kind == CategoryKind.aisle)
                  .toList();

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: _openCategorySuggestionsSheet,
                          icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                          label: const Text('Suggestions'),
                        ),
                        const Spacer(),
                        FilledButton.tonalIcon(
                          onPressed: () => _openCategorySheet(),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Rayon'),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: visibleCategories.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(28),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.storefront_outlined,
                                    size: 40,
                                    color: cs.onSurface.withValues(alpha: 0.35),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Aucun rayon configuré',
                                    style: Theme.of(context).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 8),
                                  FilledButton.tonalIcon(
                                    onPressed: _openCategorySuggestionsSheet,
                                    icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                                    label: const Text('Ajouter des rayons'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ReorderableListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                            itemCount: visibleCategories.length,
                            buildDefaultDragHandles: false,
                            onReorderItem: (oldIdx, newIdx) {
                              final moving = visibleCategories[oldIdx];
                              final target = visibleCategories[newIdx];
                              final globalOld = categories.indexWhere((c) => c.id == moving.id);
                              final globalNew = categories.indexWhere((c) => c.id == target.id);
                              if (globalOld >= 0 && globalNew >= 0) {
                                controller.reorderCategories(globalOld, globalNew);
                              }
                            },
                            itemBuilder: (context, index) {
                              final cat = visibleCategories[index];
                              final color = AppColors.fromHex(cat.colorHex);
                              final canDelete = categories.length > 1;
                              return Padding(
                                key: ValueKey(cat.id),
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Material(
                                  color: cs.surface,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: BorderSide(
                                      color: cs.outline.withValues(alpha: 0.7),
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: () => _openCategorySheet(existing: cat),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color: color.withValues(alpha: 0.16),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Icon(
                                              cat.iconData,
                                              size: 19,
                                              color: color,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  cat.name,
                                                  style: const TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                Text(
                                                  'Rayon #${index + 1}',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: cs.onSurface.withValues(alpha: 0.5),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: 'Modifier',
                                            visualDensity: VisualDensity.compact,
                                            icon: Icon(
                                              Icons.edit_outlined,
                                              size: 19,
                                              color: cs.onSurface.withValues(alpha: 0.65),
                                            ),
                                            onPressed: () => _openCategorySheet(existing: cat),
                                          ),
                                          if (canDelete)
                                            IconButton(
                                              tooltip: 'Supprimer',
                                              visualDensity: VisualDensity.compact,
                                              icon: Icon(
                                                Icons.delete_outline_rounded,
                                                size: 19,
                                                color: AppColors.danger.withValues(alpha: 0.85),
                                              ),
                                              onPressed: () => _confirmAndDeleteCategory(cat),
                                            ),
                                          ReorderableDragStartListener(
                                            index: index,
                                            child: Padding(
                                              padding: const EdgeInsets.only(
                                                left: 2,
                                                right: 2,
                                                top: 6,
                                                bottom: 6,
                                              ),
                                              child: Icon(
                                                Icons.drag_handle_rounded,
                                                color: cs.onSurface.withValues(alpha: 0.5),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
