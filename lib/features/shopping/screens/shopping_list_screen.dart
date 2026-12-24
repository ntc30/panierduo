import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_units.dart';
import '../../../core/platform/wakelock_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/category.dart';
import '../../../data/models/product.dart';
import '../../../data/models/shopping_list.dart';
import '../../../data/models/shopping_list_item.dart';
import '../../catalog/screens/catalog_screen.dart';
import '../../catalog/widgets/category_editor_sheet.dart';
import '../../catalog/widgets/category_section_header.dart';
import '../../catalog/widgets/store_picker_widgets.dart';
import '../state/shopping_controller.dart';
import '../widgets/item_editor_sheet.dart';
import '../widgets/item_photo_widgets.dart';
import '../widgets/member_badge.dart';
import '../widgets/new_list_sheet.dart';
import '../widgets/notifications_sheet.dart';
import '../widgets/pdf_export_sheet.dart';

/// Interface 02 — Onglets Rayons + Carte Hero (façon Drive / E-commerce).
class ShoppingListScreen extends ConsumerStatefulWidget {
  const ShoppingListScreen({super.key});

  @override
  ConsumerState<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends ConsumerState<ShoppingListScreen> {
  String _selectedCategoryId = 'all';
  String _selectedStore = 'all';
  String? _lastActiveListId;
  final Set<String> _collapsedCategoryIds = {};
  final Set<String> _animatingOutIds = {};
  ShoppingViewMode? _lastWakelockMode;
  bool _listsBarLocked = false;
  bool _heroCardHidden = false;
  bool _approvalsExpanded = true;
  bool _votesExpanded = true;
  static const _listsBarLockKey = 'smartpanier_lists_bar_locked_v1';
  static const _heroCardHiddenKey = 'smartpanier_hero_card_hidden_v1';

  @override
  void initState() {
    super.initState();
    _loadListsBarLock();
  }

  Future<void> _loadListsBarLock() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _listsBarLocked = prefs.getBool(_listsBarLockKey) ?? false;
      _heroCardHidden = prefs.getBool(_heroCardHiddenKey) ?? false;
    });
  }

  Future<void> _toggleHeroCardHidden() async {
    final next = !_heroCardHidden;
    setState(() => _heroCardHidden = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_heroCardHiddenKey, next);
  }

  Future<void> _toggleListsBarLock() async {
    final next = !_listsBarLocked;
    setState(() => _listsBarLocked = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_listsBarLockKey, next);
  }

  static const _monthsShort = [
    'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin',
    'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.',
  ];
  static const _daysShort = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];

  static String _formatShortDate(DateTime d) {
    final dayName = _daysShort[(d.weekday - 1).clamp(0, 6)];
    return '$dayName ${d.day} ${_monthsShort[d.month - 1]}';
  }

  @override
  void dispose() {
    WakelockService.setEnabled(false);
    super.dispose();
  }

  void _syncWakelock(ShoppingViewMode mode) {
    if (_lastWakelockMode == mode) return;
    _lastWakelockMode = mode;
    WakelockService.setEnabled(mode == ShoppingViewMode.inStore);
  }

  void _handleAnimatedCheck(String itemId) {
    setState(() => _animatingOutIds.add(itemId));
    Future.delayed(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      ref.read(shoppingControllerProvider.notifier).toggleItemChecked(itemId);
      setState(() => _animatingOutIds.remove(itemId));
    });
  }

  void _openEditor(BuildContext context, ShoppingListItem item) {
    final state = ref.read(shoppingControllerProvider);
    final controller = ref.read(shoppingControllerProvider.notifier);
    final isEventList = state.activeList?.isEvent ?? false;
    final editorCategories = state.sortedCategories.where((c) {
      if (c.id == item.categoryId) return true;
      return isEventList ? c.kind == CategoryKind.person : c.kind == CategoryKind.aisle;
    }).toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => ItemEditorSheet(
        item: item,
        categories: editorCategories,
        addedBy: state.userById(item.addedByUserId),
        knownStores: state.knownStores,
        onSave: ({
          required name,
          required categoryId,
          required quantity,
          required unit,
          brand,
          unitPrice,
          store,
          photoUrl,
          needsVote,
          note,
        }) {
          controller.updateItemDetails(
            itemId: item.id,
            name: name,
            categoryId: categoryId,
            quantity: quantity,
            unit: unit,
            brand: brand,
            unitPrice: unitPrice,
            store: store,
            updateStore: true,
            photoUrl: photoUrl,
            updatePhoto: true,
            needsVote: needsVote,
            note: note,
          );
        },
        onDelete: () => controller.removeItem(item.id),
      ),
    );
  }

  void _openNewListSheet(BuildContext context) {
    final state = ref.read(shoppingControllerProvider);
    final controller = ref.read(shoppingControllerProvider.notifier);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => NewListSheet(
        favorites: state.favoriteProducts,
        mostPurchased: state.mostPurchasedProducts,
        onCreate: ({
          required name,
          required visibility,
          kind = ShoppingListKind.shopping,
          scheduledDate,
          colorHex,
          required preselectedProducts,
        }) {
          final id = controller.createList(
            name: name,
            visibility: visibility,
            kind: kind,
            scheduledDate: scheduledDate,
            colorHex: colorHex,
            preselectedProducts: preselectedProducts,
          );
          if (id == null && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Limite de listes actives atteinte (plan Free).'),
              ),
            );
          }
        },
      ),
    );
  }

  void _openAddPersonSheet(BuildContext context) {
    final controller = ref.read(shoppingControllerProvider.notifier);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Consumer(
        builder: (ctx, sheetRef, _) {
          final existingPeople = sheetRef
              .watch(shoppingControllerProvider)
              .sortedCategories
              .where((c) => c.kind == CategoryKind.person)
              .toList();
          final existingNames = existingPeople
              .map((c) => c.name.trim().toLowerCase())
              .toSet();
          final suggestions = ShoppingCategory.suggestions
              .where((s) =>
                  s.kind == CategoryKind.person &&
                  !existingNames.contains(s.name.toLowerCase()))
              .toList();
          return SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Personnes de la liste',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pour regrouper vos idées cadeaux ou achats par personne dans cette liste.',
                    style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(fontSize: 12.5),
                  ),
                  if (existingPeople.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Déjà ajoutées (${existingPeople.length})',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    for (final p in existingPeople)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: AppColors.fromHex(p.colorHex).withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            p.iconData,
                            size: 18,
                            color: AppColors.fromHex(p.colorHex),
                          ),
                        ),
                        title: Text(
                          p.name,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                        ),
                        onTap: () {
                          setState(() => _selectedCategoryId = p.id);
                          Navigator.pop(ctx);
                        },
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Modifier',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              onPressed: () async {
                                final s = sheetRef.read(shoppingControllerProvider);
                                final productCount = s.snapshot.products
                                    .where((pr) => pr.defaultCategoryId == p.id)
                                    .length;
                                final itemCount = s.snapshot.items
                                    .where((it) => it.categoryId == p.id)
                                    .length;
                                final res = await CategoryEditorSheet.show(
                                  ctx,
                                  existing: p,
                                  initialKind: CategoryKind.person,
                                  canDelete: s.snapshot.categories.length > 1,
                                  linkedProductCount: productCount,
                                  linkedItemCount: itemCount,
                                );
                                if (res == null) return;
                                if (res.deleted) {
                                  controller.deleteCategory(p.id);
                                } else {
                                  controller.updateCategory(
                                    categoryId: p.id,
                                    name: res.name,
                                    iconName: res.iconName,
                                    colorHex: res.colorHex,
                                    kind: CategoryKind.person,
                                  );
                                }
                              },
                            ),
                            if (sheetRef.read(shoppingControllerProvider).snapshot.categories.length > 1)
                              IconButton(
                                tooltip: 'Supprimer',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: AppColors.danger,
                                ),
                                onPressed: () async {
                                  final s = sheetRef.read(shoppingControllerProvider);
                                  final productCount = s.snapshot.products
                                      .where((pr) => pr.defaultCategoryId == p.id)
                                      .length;
                                  final itemCount = s.snapshot.items
                                      .where((it) => it.categoryId == p.id)
                                      .length;
                                  final ok = await CategoryEditorSheet.confirmDelete(
                                    ctx,
                                    categoryName: p.name,
                                    linkedProductCount: productCount,
                                    linkedItemCount: itemCount,
                                  );
                                  if (ok) controller.deleteCategory(p.id);
                                },
                              ),
                          ],
                        ),
                      ),
                  ],
                  if (suggestions.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Suggestions rapides',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: suggestions.map((s) {
                        final c = AppColors.fromHex(s.colorHex);
                        return ActionChip(
                          avatar: Icon(
                            ShoppingCategory.iconForName(s.iconName),
                            size: 16,
                            color: c,
                          ),
                          label: Text(s.name),
                          onPressed: () => controller.addCustomCategory(
                            name: s.name,
                            iconName: s.iconName,
                            colorHex: s.colorHex,
                            kind: CategoryKind.person,
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        final result = await CategoryEditorSheet.show(
                          context,
                          initialKind: CategoryKind.person,
                          canDelete: false,
                        );
                        if (result != null && result.name.trim().isNotEmpty) {
                          controller.addCustomCategory(
                            name: result.name,
                            iconName: result.iconName,
                            colorHex: result.colorHex,
                            kind: CategoryKind.person,
                          );
                        }
                      },
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                      label: const Text('Créer une personne personnalisée'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openVoteRequestSheet(BuildContext context, ShoppingListItem item) {
    final controller = ref.read(shoppingControllerProvider.notifier);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Consumer(
        builder: (ctx, sheetRef, _) {
          final state = sheetRef.watch(shoppingControllerProvider);
          final current = state.snapshot.items.firstWhere(
            (i) => i.id == item.id,
            orElse: () => item,
          );
          final members = state.snapshot.members
              .map((m) => state.userById(m.userId))
              .where((u) => u.id != state.snapshot.currentUserId)
              .toList();
          final myVote = current.voteBy(state.snapshot.currentUserId);
          final cs = Theme.of(ctx).colorScheme;

          return SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.85,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.thumbs_up_down_rounded, color: cs.primary, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Avis sur « ${current.name} »',
                          style: Theme.of(ctx).textTheme.titleLarge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Photo',
                        onPressed: () async {
                          final p = await pickItemPhotoWithSheet(ctx);
                          if (p != null) {
                            controller.updateItemPhoto(current.id, p);
                          }
                        },
                        icon: Icon(
                          current.photoUrl != null && current.photoUrl!.isNotEmpty
                              ? Icons.photo_rounded
                              : Icons.photo_camera_outlined,
                          color: current.photoUrl != null && current.photoUrl!.isNotEmpty
                              ? cs.primary
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'À qui demander la validation ?',
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontSize: 13.5),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        avatar: const Icon(Icons.groups_rounded, size: 16),
                        label: const Text('Tout le foyer'),
                        selected: current.needsVote && current.voteTargetUserId == null,
                        onSelected: (_) {
                          controller.toggleItemNeedsVote(current.id, true);
                          Navigator.pop(ctx);
                        },
                      ),
                      for (final u in members)
                        ChoiceChip(
                          avatar: MemberBadge(
                            user: u,
                            compact: true,
                            showName: false,
                          ),
                          label: Text(u.displayName),
                          selected: current.needsVote && current.voteTargetUserId == u.id,
                          onSelected: (_) {
                            controller.toggleItemNeedsVote(
                              current.id,
                              true,
                              targetUserId: u.id,
                            );
                            Navigator.pop(ctx);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Mon vote',
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontSize: 13.5),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            backgroundColor: myVote == 'up'
                                ? AppColors.primary.withValues(alpha: 0.14)
                                : null,
                            side: BorderSide(
                              color: AppColors.primary.withValues(
                                alpha: myVote == 'up' ? 1 : 0.45,
                              ),
                            ),
                          ),
                          onPressed: () {
                            controller.voteOnItem(current.id, 'up');
                            Navigator.pop(ctx);
                          },
                          icon: const Icon(Icons.thumb_up_rounded, size: 17),
                          label: Text('Oui (${current.thumbsUpCount})'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.danger,
                            backgroundColor: myVote == 'down'
                                ? AppColors.danger.withValues(alpha: 0.14)
                                : null,
                            side: BorderSide(
                              color: AppColors.danger.withValues(
                                alpha: myVote == 'down' ? 1 : 0.45,
                              ),
                            ),
                          ),
                          onPressed: () {
                            controller.voteOnItem(current.id, 'down');
                            Navigator.pop(ctx);
                          },
                          icon: const Icon(Icons.thumb_down_rounded, size: 17),
                          label: Text('Non (${current.thumbsDownCount})'),
                        ),
                      ),
                    ],
                  ),
                  if (current.needsVote || current.votes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () {
                          controller.toggleItemNeedsVote(current.id, false);
                          Navigator.pop(ctx);
                        },
                        icon: const Icon(Icons.close_rounded, size: 16),
                        label: const Text('Retirer la demande'),
                      ),
                    ),
                  ],
                ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _openQuickAddSheet(BuildContext context) {
    final state = ref.read(shoppingControllerProvider);
    final isEventList = state.activeList?.isEvent ?? false;
    final preferredCatId = (isEventList && _selectedCategoryId != 'all')
        ? _selectedCategoryId
        : null;
    final preferredStore =
        (_selectedStore != 'all' && _selectedStore != '__none__')
            ? _selectedStore
            : null;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: true,
      showDragHandle: true,
      builder: (_) => _QuickAddSheet(
        isEventContext: isEventList,
        preferredCategoryId: preferredCatId,
        preferredStore: preferredStore,
      ),
    );
  }

  void _openCartSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _CartSheet(),
    );
  }

  void _openNotificationsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => const NotificationsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(shoppingControllerProvider);
    final controller = ref.read(shoppingControllerProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final list = state.activeList;
    final inStore = state.mode == ShoppingViewMode.inStore;

    // Réinitialise les filtres si on change de liste depuis Listes/Agenda
    if (list?.id != _lastActiveListId) {
      _lastActiveListId = list?.id;
      _selectedCategoryId = 'all';
      _selectedStore = 'all';
    }

    _syncWakelock(state.mode);

    final unchecked = state.uncheckedItems;
    final checked = state.checkedItems;
    final total = unchecked.length + checked.length;
    final isEventList = list?.isEvent ?? false;

    // Magasins présents dans les articles restants de la liste active
    final storeCounts = <String, int>{};
    var noStoreCount = 0;
    final storeLabels = <String, String>{};
    for (final item in unchecked) {
      final s = item.store?.trim();
      if (s == null || s.isEmpty) {
        noStoreCount++;
      } else {
        final key = s.toLowerCase();
        storeLabels.putIfAbsent(key, () => s);
        storeCounts[key] = (storeCounts[key] ?? 0) + 1;
      }
    }
    final activeStoreKeys = storeCounts.keys.toList()
      ..sort((a, b) => storeLabels[a]!.toLowerCase().compareTo(storeLabels[b]!.toLowerCase()));
    final hasAnyStoreInList = activeStoreKeys.isNotEmpty;
    if (_selectedStore != 'all' &&
        _selectedStore != '__none__' &&
        !storeCounts.containsKey(_selectedStore.toLowerCase())) {
      _selectedStore = 'all';
    }
    if (!hasAnyStoreInList && _selectedStore != 'all') {
      _selectedStore = 'all';
    }

    final storeFiltered = unchecked.where((i) {
      if (_selectedStore == 'all') return true;
      final s = i.store?.trim();
      if (_selectedStore == '__none__') return s == null || s.isEmpty;
      return s != null && s.toLowerCase() == _selectedStore.toLowerCase();
    }).toList();

    final usedCatIds = storeFiltered.map((i) => i.categoryId).toSet();
    final categories = state.sortedCategories.where((c) {
      if (usedCatIds.contains(c.id)) return true;
      return isEventList ? c.kind == CategoryKind.person : c.kind == CategoryKind.aisle;
    }).toList();
    // Si le rayon/personne filtré n'existe plus (ex: supprimé), repasse sur "Tous"
    if (_selectedCategoryId != 'all' &&
        !categories.any((c) => c.id == _selectedCategoryId)) {
      _selectedCategoryId = 'all';
    }
    final currentUid = state.snapshot.currentUserId;
    final voteRequestedItems = unchecked.where((i) {
      if (!i.needsVote && i.votes.isEmpty) return false;
      final targetId = i.voteTargetUserId;
      if (targetId != null && targetId.isNotEmpty) {
        // Demande ciblée : disparaît du bandeau dès que la personne a voté.
        if (i.voteBy(targetId) != null) return false;
      } else if (i.voteBy(currentUid) != null) {
        // Avis général : disparaît du bandeau pour celui qui a déjà voté.
        return false;
      }
      return true;
    }).toList();

    // Filtre actif selon magasin + onglet rayon
    final filteredItems = _selectedCategoryId == 'all'
        ? [...storeFiltered]
        : storeFiltered.where((i) => i.categoryId == _selectedCategoryId).toList();

    // Tri par ordre de rayon quand "Tous" est sélectionné
    if (_selectedCategoryId == 'all') {
      final orderMap = {for (var i = 0; i < categories.length; i++) categories[i].id: i};
      filteredItems.sort((a, b) {
        final oa = orderMap[a.categoryId] ?? 99;
        final ob = orderMap[b.categoryId] ?? 99;
        if (oa != ob) return oa.compareTo(ob);
        return a.createdAt.compareTo(b.createdAt);
      });
    }

    return Stack(
      children: [
        Column(
          children: [
            // Barre supérieure compacte (sans texte PanierDuo, zéro débordement ni troncature)
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 10, 6),
                child: Row(
                  children: [
                    // Bascule Préparation / En magasin à gauche
                    InkWell(
                      onTap: () => controller.setViewMode(
                        inStore
                            ? ShoppingViewMode.preparation
                            : ShoppingViewMode.inStore,
                      ),
                      borderRadius: BorderRadius.circular(999),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                        decoration: BoxDecoration(
                          color: inStore ? cs.primary : cs.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: inStore ? cs.primary : cs.outline,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              inStore
                                  ? Icons.wb_sunny_rounded
                                  : Icons.shopping_cart_outlined,
                              size: 15,
                              color: inStore ? cs.onPrimary : cs.onSurface,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              inStore ? 'En magasin' : 'Mode magasin',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: inStore ? cs.onPrimary : cs.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (list != null)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.all(6),
                        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                        tooltip: 'Imprimer / Partager PDF',
                        onPressed: () => showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => PdfExportSheet(list: list),
                        ),
                        icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                      ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.all(6),
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      tooltip: 'Notifications',
                      onPressed: () => _openNotificationsSheet(context),
                      icon: Badge(
                        isLabelVisible: state.unreadNotificationsCount > 0,
                        label: Text(
                          '${state.unreadNotificationsCount}',
                          style: const TextStyle(fontSize: 10),
                        ),
                        child: const Icon(Icons.notifications_outlined, size: 21),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.all(6),
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      tooltip: state.snapshot.isDarkMode ? 'Mode clair' : 'Mode sombre',
                      onPressed: controller.toggleThemeMode,
                      icon: Icon(
                        state.snapshot.isDarkMode
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
                        size: 20,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.all(6),
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      tooltip: 'Nouvelle liste',
                      onPressed: () => _openNewListSheet(context),
                      icon: const Icon(Icons.playlist_add_rounded, size: 22),
                    ),
                  ],
                ),
              ),
            ),

            // Barre horizontale scrollable des listes + bouton cadenas (masquée en Mode magasin pour mieux voir les articles)
            if (!inStore && state.activeLists.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 34,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          physics: _listsBarLocked
                              ? const NeverScrollableScrollPhysics()
                              : const BouncingScrollPhysics(),
                          itemCount: state.activeLists.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 6),
                          itemBuilder: (_, idx) {
                            final l = state.activeLists[idx];
                            final selected = l.id == list?.id;
                            final color = l.colorHex != null
                                ? AppColors.fromHex(l.colorHex!, fallback: cs.primary)
                                : cs.primary;
                            return InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: _listsBarLocked
                                  ? null
                                  : () {
                                      controller.selectList(l.id);
                                      setState(() => _selectedCategoryId = 'all');
                                    },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? color.withValues(alpha: 0.22)
                                      : cs.surface.withValues(alpha: 0.8),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: selected
                                        ? color
                                        : cs.outline.withValues(alpha: 0.6),
                                    width: selected ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 7,
                                      height: 7,
                                      decoration: BoxDecoration(
                                        color: color,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      l.name,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: selected
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: selected
                                            ? cs.onSurface
                                            : cs.onSurface.withValues(alpha: 0.72),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      padding: EdgeInsets.zero,
                      tooltip: _listsBarLocked
                          ? 'Déverrouiller les listes'
                          : 'Verrouiller les listes',
                      onPressed: _toggleListsBarLock,
                      icon: Icon(
                        _listsBarLocked
                            ? Icons.lock_rounded
                            : Icons.lock_open_rounded,
                        size: 17,
                        color: _listsBarLocked
                            ? cs.primary
                            : cs.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      padding: EdgeInsets.zero,
                      tooltip: _heroCardHidden
                          ? 'Afficher le nom de la liste'
                          : 'Masquer le nom de la liste',
                      onPressed: _toggleHeroCardHidden,
                      icon: Icon(
                        _heroCardHidden
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 17,
                        color: _heroCardHidden
                            ? cs.primary
                            : cs.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
              ),

            // Si une seule liste active, garde un petit bouton discret pour masquer / réafficher la carte.
            if (!inStore && state.activeLists.length <= 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 12, 4),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _toggleHeroCardHidden,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      foregroundColor: _heroCardHidden
                          ? cs.primary
                          : cs.onSurface.withValues(alpha: 0.6),
                    ),
                    icon: Icon(
                      _heroCardHidden
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 15,
                    ),
                    label: Text(
                      _heroCardHidden
                          ? 'Afficher « ${list?.name ?? 'la liste'} »'
                          : 'Masquer la carte',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                ),
              ),

            // CARTE HERO avec anneau de progression, couleur de liste, swipe gauche/droite & avatars
            // Masquée automatiquement en Mode magasin OU manuellement via le bouton œil.
            if (!inStore && !_heroCardHidden)
            Builder(
              builder: (context) {
                final accent = list?.colorHex != null
                    ? AppColors.fromHex(list!.colorHex!, fallback: cs.primary)
                    : cs.primary;
                final lists = state.activeLists;
                void switchByDelta(int delta) {
                  if (_listsBarLocked || lists.length < 2 || list == null) return;
                  final idx = lists.indexWhere((l) => l.id == list.id);
                  if (idx < 0) return;
                  final nextIdx = idx + delta;
                  if (nextIdx < 0 || nextIdx >= lists.length) return;
                  controller.selectList(lists[nextIdx].id);
                  setState(() => _selectedCategoryId = 'all');
                }
                return GestureDetector(
                  onHorizontalDragEnd: (_listsBarLocked || lists.length < 2)
                      ? null
                      : (details) {
                          final v = details.primaryVelocity ?? 0;
                          if (v < -180) {
                            switchByDelta(1);
                          } else if (v > 180) {
                            switchByDelta(-1);
                          }
                        },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          accent.withValues(alpha: 0.22),
                          cs.surface,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      children: [
                        // Anneau de progression animé
                        _ProgressRing(
                          progress: state.activeProgress,
                          color: accent,
                          trackColor: cs.outline.withValues(alpha: 0.85),
                          size: 56,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  list?.name ?? 'Mes courses',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontSize: 17.5),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (list != null) ...[
                                const SizedBox(width: 6),
                                Icon(
                                  list.isShared
                                      ? Icons.group_rounded
                                      : Icons.lock_outline_rounded,
                                  size: 14,
                                  color: list.isShared
                                      ? cs.primary
                                      : cs.onSurface.withValues(alpha: 0.55),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            total == 0
                                ? 'Aucun article pour le moment'
                                : unchecked.isEmpty
                                    ? 'Tout est dans le panier 🎉'
                                    : '${unchecked.length} restant${unchecked.length > 1 ? 's' : ''} sur $total • ${state.snapshot.household.name}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: cs.onSurface.withValues(alpha: 0.75),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (list?.scheduledDate != null ||
                              (list?.isRecurring ?? false) ||
                              state.activeListEstimatedTotal != null) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                if (list?.scheduledDate != null ||
                                    (list?.isRecurring ?? false))
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: cs.surfaceContainer
                                          .withValues(alpha: 0.9),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: cs.outline.withValues(alpha: 0.6),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          list!.isRecurring
                                              ? Icons.repeat_rounded
                                              : Icons.calendar_today_rounded,
                                          size: 11,
                                          color: cs.primary,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          [
                                            if (list.scheduledDate != null)
                                              _formatShortDate(list.scheduledDate!),
                                            if (list.isRecurring)
                                              list.recurrence.shortLabel,
                                          ].join(' • '),
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: cs.onSurface
                                                .withValues(alpha: 0.85),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                if (state.activeListEstimatedTotal != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'Estimé : ${AppUnits.formatPrice(state.activeListEstimatedTotal!)}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: accent,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Avatars empilés du foyer
                    _AvatarStack(
                      users: state.snapshot.members
                          .map((m) => state.userById(m.userId))
                          .take(3)
                          .toList(),
                    ),
                  ],
                ),
              ),
                  ),
                );
              },
            ),

            // Bandeau "À valider" (repliable + scrollable + "Tout accepter")
            if (state.pendingApprovalItems.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(
                          () => _approvalsExpanded = !_approvalsExpanded,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.hourglass_top_rounded,
                              size: 16,
                              color: AppColors.warning,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                state.canCurrentUserApprove
                                    ? 'À valider (${state.pendingApprovalItems.length})'
                                    : 'En attente de validation (${state.pendingApprovalItems.length})',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.warning,
                                ),
                              ),
                            ),
                            if (state.canCurrentUserApprove &&
                                state.pendingApprovalItems.length > 1)
                              Padding(
                                padding: const EdgeInsets.only(right: 4),
                                child: FilledButton.tonalIcon(
                                  onPressed: controller.approveAllPendingItems,
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    backgroundColor: AppColors.primary
                                        .withValues(alpha: 0.18),
                                    foregroundColor: AppColors.primary,
                                  ),
                                  icon: const Icon(
                                    Icons.done_all_rounded,
                                    size: 15,
                                  ),
                                  label: const Text(
                                    'Tout accepter',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            AnimatedRotation(
                              turns: _approvalsExpanded ? 0 : -0.25,
                              duration: const Duration(milliseconds: 180),
                              child: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 19,
                                color: AppColors.warning,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_approvalsExpanded) ...[
                        const SizedBox(height: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 170),
                          child: SingleChildScrollView(
                            child: Column(
                              children: [
                                for (final pItem in state.pendingApprovalItems)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Row(
                                      children: [
                                        MemberBadge(
                                          user: state
                                              .userById(pItem.addedByUserId),
                                          compact: true,
                                          showName: false,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            '${pItem.name} (${AppUnits.formatQtyWithUnit(pItem.quantity, pItem.unit)})',
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        if (state.canCurrentUserApprove) ...[
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            tooltip: 'Refuser',
                                            onPressed: () => controller
                                                .rejectItem(pItem.id),
                                            icon: const Icon(
                                              Icons.thumb_down_rounded,
                                              size: 19,
                                              color: AppColors.danger,
                                            ),
                                          ),
                                          IconButton.filledTonal(
                                            visualDensity:
                                                VisualDensity.compact,
                                            tooltip: 'Valider',
                                            style: IconButton.styleFrom(
                                              backgroundColor: AppColors.primary
                                                  .withValues(alpha: 0.16),
                                            ),
                                            onPressed: () => controller
                                                .approveItem(pItem.id),
                                            icon: const Icon(
                                              Icons.thumb_up_rounded,
                                              size: 19,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

            // Bandeau "Avis demandés (👍 / 👎)" (repliable + scrollable)
            if (voteRequestedItems.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: cs.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () =>
                            setState(() => _votesExpanded = !_votesExpanded),
                        child: Row(
                          children: [
                            Icon(
                              Icons.thumbs_up_down_rounded,
                              size: 16,
                              color: cs.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Avis demandés (${voteRequestedItems.length})',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: cs.primary,
                                ),
                              ),
                            ),
                            AnimatedRotation(
                              turns: _votesExpanded ? 0 : -0.25,
                              duration: const Duration(milliseconds: 180),
                              child: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 19,
                                color: cs.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_votesExpanded) ...[
                        const SizedBox(height: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 170),
                          child: SingleChildScrollView(
                            child: Column(
                              children: [
                                for (final vItem in voteRequestedItems)
                                  Builder(
                                    builder: (context) {
                                      final targetId = vItem.voteTargetUserId;
                                      final targetName = targetId != null
                                          ? state
                                              .userById(targetId)
                                              .displayName
                                          : null;
                                      final targetVote = targetId != null
                                          ? vItem.voteBy(targetId)
                                          : null;
                                      final statusText = targetName == null
                                          ? null
                                          : (targetVote == 'up'
                                              ? '👍 Validé par $targetName'
                                              : (targetVote == 'down'
                                                  ? '👎 Refusé par $targetName'
                                                  : (targetId == currentUid
                                                      ? '⏳ Ton avis est demandé'
                                                      : '⏳ Avis demandé à $targetName')));
                                      return Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 6),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: InkWell(
                                                onTap: () =>
                                                    _openVoteRequestSheet(
                                                  context,
                                                  vItem,
                                                ),
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      vItem.name,
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                    if (statusText != null)
                                                      Text(
                                                        statusText,
                                                        style: TextStyle(
                                                          fontSize: 10.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: targetVote ==
                                                                  'up'
                                                              ? AppColors
                                                                  .primary
                                                              : (targetVote ==
                                                                      'down'
                                                                  ? AppColors
                                                                      .danger
                                                                  : cs.onSurface
                                                                      .withValues(
                                                                      alpha:
                                                                          0.65,
                                                                    )),
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            _VoteChip(
                                              isUp: true,
                                              count: vItem.thumbsUpCount,
                                              selected: vItem.voteBy(state
                                                      .snapshot
                                                      .currentUserId) ==
                                                  'up',
                                              onTap: () => controller
                                                  .voteOnItem(vItem.id, 'up'),
                                            ),
                                            const SizedBox(width: 6),
                                            _VoteChip(
                                              isUp: false,
                                              count: vItem.thumbsDownCount,
                                              selected: vItem.voteBy(state
                                                      .snapshot
                                                      .currentUserId) ==
                                                  'down',
                                              onTap: () => controller
                                                  .voteOnItem(vItem.id, 'down'),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

            // FILTRE PAR MAGASIN (affiché automatiquement dès qu'un article a un magasin)
            if (hasAnyStoreInList)
              SizedBox(
                height: 44,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
                  scrollDirection: Axis.horizontal,
                  children: [
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(Icons.storefront_rounded, size: 14),
                      label: Text('Tous (${unchecked.length})', style: const TextStyle(fontSize: 11.5)),
                      selected: _selectedStore == 'all',
                      onSelected: (_) => setState(() {
                        _selectedStore = 'all';
                        _selectedCategoryId = 'all';
                      }),
                    ),
                    for (final key in activeStoreKeys)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          avatar: Icon(
                            StoreDirectory.iconForStore(storeLabels[key]!),
                            size: 14,
                            color: _selectedStore.toLowerCase() == key
                                ? cs.onPrimary
                                : cs.primary,
                          ),
                          label: Text(
                            '${storeLabels[key]!} (${storeCounts[key]})',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          selected: _selectedStore.toLowerCase() == key,
                          selectedColor: cs.primary,
                          labelStyle: TextStyle(
                            fontSize: 11.5,
                            color: _selectedStore.toLowerCase() == key
                                ? cs.onPrimary
                                : cs.onSurface,
                          ),
                          onSelected: (_) => setState(() {
                            _selectedStore = storeLabels[key]!;
                            _selectedCategoryId = 'all';
                          }),
                        ),
                      ),
                    if (noStoreCount > 0)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            'Sans magasin ($noStoreCount)',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          selected: _selectedStore == '__none__',
                          onSelected: (_) => setState(() {
                            _selectedStore = '__none__';
                            _selectedCategoryId = 'all';
                          }),
                        ),
                      ),
                  ],
                ),
              ),

            // ONGLETS RAYONS HORIZONTAUX AVEC COMPTEURS
            SizedBox(
              height: 54,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                scrollDirection: Axis.horizontal,
                children: [
                  _RayonPill(
                    label: 'Tous',
                    count: storeFiltered.length,
                    selected: _selectedCategoryId == 'all',
                    accentColor: cs.primary,
                    onTap: () => setState(() => _selectedCategoryId = 'all'),
                  ),
                  for (final cat in categories)
                    Builder(
                      builder: (context) {
                        final count = storeFiltered
                            .where((i) => i.categoryId == cat.id)
                            .length;
                        final alwaysShow =
                            isEventList && cat.kind == CategoryKind.person;
                        if (count == 0 && !alwaysShow && _selectedCategoryId != cat.id) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: _RayonPill(
                            label: cat.name,
                            icon: cat.iconData,
                            count: count,
                            selected: _selectedCategoryId == cat.id,
                            accentColor: AppColors.fromHex(cat.colorHex),
                            onTap: () => setState(() => _selectedCategoryId = cat.id),
                          ),
                        );
                      },
                    ),
                  if (isEventList)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ActionChip(
                        avatar: Icon(Icons.person_add_alt_1_rounded, size: 15, color: cs.primary),
                        label: const Text('+ Personne', style: TextStyle(fontSize: 12)),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _openAddPersonSheet(context),
                      ),
                    ),
                ],
              ),
            ),

            // LISTE DES CARTES PRODUITS
            Expanded(
              child: state.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : filteredItems.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(32, 0, 32, 84),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 58,
                                  height: 58,
                                  decoration: BoxDecoration(
                                    color: cs.primaryContainer,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    checked.isNotEmpty && _selectedCategoryId == 'all'
                                        ? Icons.celebration_rounded
                                        : Icons.check_circle_outline_rounded,
                                    color: cs.primary,
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  _selectedCategoryId == 'all'
                                      ? (checked.isNotEmpty
                                          ? 'Panier complet !'
                                          : 'Liste vide')
                                      : (isEventList
                                          ? 'Rien pour cette personne'
                                          : 'Rien dans ce rayon'),
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _selectedCategoryId == 'all'
                                      ? 'Appuyez sur « + Article » en bas pour ajouter un produit ou piocher dans vos favoris.'
                                      : (isEventList
                                          ? 'Aucun élément restant ici.'
                                          : 'Tous les articles de ce rayon ont été pris.'),
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                if (_selectedCategoryId != 'all') ...[
                                  const SizedBox(height: 12),
                                  TextButton(
                                    onPressed: () =>
                                        setState(() => _selectedCategoryId = 'all'),
                                    child: Text(
                                      isEventList ? 'Tout voir' : 'Voir tous les rayons',
                                    ),
                                  ),
                                ] else if (checked.isNotEmpty && list != null) ...[
                                  const SizedBox(height: 14),
                                  FilledButton.icon(
                                    onPressed: () => controller.completeList(list.id),
                                    icon: const Icon(Icons.task_alt_rounded, size: 18),
                                    label: const Text('Terminer les courses'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        )
                      : Builder(
                          builder: (context) {
                            // Regroupe les articles filtrés par rayon (dans l'ordre personnalisé)
                            final grouped = <String, List<ShoppingListItem>>{};
                            for (final item in filteredItems) {
                              grouped
                                  .putIfAbsent(item.categoryId, () => [])
                                  .add(item);
                            }
                            final orderedCats = categories
                                .where((c) => (grouped[c.id]?.isNotEmpty ?? false))
                                .toList();
                            final allCollapsed = orderedCats.isNotEmpty &&
                                orderedCats.every(
                                  (c) => _collapsedCategoryIds.contains(c.id),
                                );

                            return ListView(
                              padding: const EdgeInsets.fromLTRB(16, 2, 16, 100),
                              children: [
                                if (orderedCats.length > 1)
                                  CollapseAllSectionsRow(
                                    allCollapsed: allCollapsed,
                                    onToggleAll: () => setState(() {
                                      if (allCollapsed) {
                                        _collapsedCategoryIds.removeAll(
                                          orderedCats.map((c) => c.id),
                                        );
                                      } else {
                                        _collapsedCategoryIds.addAll(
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
                                        _collapsedCategoryIds.contains(cat.id),
                                    onToggle: () => setState(() {
                                      if (_collapsedCategoryIds.contains(cat.id)) {
                                        _collapsedCategoryIds.remove(cat.id);
                                      } else {
                                        _collapsedCategoryIds.add(cat.id);
                                      }
                                    }),
                                  ),
                                  AnimatedSize(
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOutCubic,
                                    alignment: Alignment.topCenter,
                                    child: _collapsedCategoryIds.contains(cat.id)
                                        ? const SizedBox.shrink()
                                        : Column(
                                            children: [
                                              for (final item in grouped[cat.id]!)
                                    Builder(
                                      builder: (context) {
                                        final catColor =
                                            AppColors.fromHex(cat.colorHex);
                                        final addedBy =
                                            state.userById(item.addedByUserId);
                                        final isFav = state
                                                .productById(item.productId)
                                                ?.isFavorite ??
                                            false;

                                        return Padding(
                                          padding: const EdgeInsets.only(bottom: 10),
                                          child: AnimatedSize(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              child: AnimatedOpacity(
                                duration: const Duration(milliseconds: 190),
                                opacity: _animatingOutIds.contains(item.id) ? 0 : 1,
                                child: Dismissible(
                                  key: ValueKey('drive_${item.id}'),
                                  direction: DismissDirection.endToStart,
                                  onDismissed: (_) => controller.removeItem(item.id),
                                  background: Container(
                                    alignment: Alignment.centerRight,
                                    padding: const EdgeInsets.only(right: 20),
                                    decoration: BoxDecoration(
                                      color: AppColors.danger.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: AppColors.danger,
                                    ),
                                  ),
                                  child: Material(
                                    color: cs.surface,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                      side: BorderSide(
                                        color: inStore
                                            ? catColor.withValues(alpha: 0.45)
                                            : cs.outline.withValues(alpha: 0.72),
                                        width: inStore ? 1.4 : 1,
                                      ),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: () => inStore
                                          ? _handleAnimatedCheck(item.id)
                                          : _openEditor(context, item),
                                      child: Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: inStore ? 14 : 11,
                                        ),
                                        child: Row(
                                          children: [
                                            // Tuile icône / photo (cliquable pour cocher ou agrandir)
                                            GestureDetector(
                                              onTap: () {
                                                if (item.photoUrl != null &&
                                                    item.photoUrl!.isNotEmpty &&
                                                    !inStore) {
                                                  showItemPhotoViewer(
                                                    context,
                                                    title: item.name,
                                                    photoUrl: item.photoUrl!,
                                                    onReplace: () async {
                                                      final p =
                                                          await pickItemPhotoWithSheet(context);
                                                      if (p != null) {
                                                        controller.updateItemPhoto(
                                                          item.id,
                                                          p,
                                                        );
                                                      }
                                                    },
                                                    onRemove: () =>
                                                        controller.updateItemPhoto(
                                                      item.id,
                                                      null,
                                                    ),
                                                  );
                                                } else {
                                                  _handleAnimatedCheck(item.id);
                                                }
                                              },
                                              child: Container(
                                                width: inStore ? 48 : 44,
                                                height: inStore ? 48 : 44,
                                                decoration: BoxDecoration(
                                                  color: catColor.withValues(alpha: 0.16),
                                                  borderRadius: BorderRadius.circular(14),
                                                ),
                                                clipBehavior: Clip.antiAlias,
                                                child: item.photoUrl != null &&
                                                        item.photoUrl!.isNotEmpty
                                                    ? ItemPhotoImage(
                                                        photoUrl: item.photoUrl!,
                                                      )
                                                    : (item.iconEmoji != null &&
                                                            item.iconEmoji!.isNotEmpty
                                                        ? Center(
                                                            child: Text(
                                                              item.iconEmoji!,
                                                              style: TextStyle(
                                                                fontSize: inStore ? 24 : 21,
                                                              ),
                                                            ),
                                                          )
                                                        : Icon(
                                                            cat.iconData,
                                                            color: catColor,
                                                            size: inStore ? 24 : 22,
                                                          )),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            // Nom + rayon/note + favori
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Flexible(
                                                        child: Text(
                                                          item.name,
                                                          style: TextStyle(
                                                            fontSize: inStore ? 16.5 : 15,
                                                            fontWeight: FontWeight.w700,
                                                            color: cs.onSurface,
                                                          ),
                                                          overflow: TextOverflow.ellipsis,
                                                        ),
                                                      ),
                                                      if (isFav) ...[
                                                        const SizedBox(width: 4),
                                                        const Icon(
                                                          Icons.star_rounded,
                                                          size: 14,
                                                          color: AppColors.warning,
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                  const SizedBox(height: 3),
                                                  Row(
                                                    children: [
                                                      Flexible(
                                                        child: Text(
                                                          [
                                                            if (item.store != null &&
                                                                item.store!.isNotEmpty)
                                                              item.store!,
                                                            if (item.brand != null &&
                                                                item.brand!.isNotEmpty)
                                                              item.brand!,
                                                            if (item.note != null &&
                                                                item.note!.isNotEmpty)
                                                              item.note!,
                                                            if ((item.store == null ||
                                                                    item.store!.isEmpty) &&
                                                                (item.brand == null ||
                                                                    item.brand!.isEmpty) &&
                                                                (item.note == null ||
                                                                    item.note!.isEmpty))
                                                              addedBy.displayName,
                                                          ].join(' · '),
                                                          style: TextStyle(
                                                            fontSize: 12,
                                                            color: cs.onSurface
                                                                .withValues(alpha: 0.6),
                                                          ),
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 6),
                                                      MemberBadge(
                                                        user: addedBy,
                                                        compact: true,
                                                        showName: false,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Tooltip(
                                                        message: item.needsVote || item.votes.isNotEmpty
                                                            ? 'Voir / changer la demande d’avis'
                                                            : 'Demander l’avis d’une personne (👍 / 👎)',
                                                        child: InkWell(
                                                          borderRadius: BorderRadius.circular(8),
                                                          onTap: () => _openVoteRequestSheet(context, item),
                                                          child: Padding(
                                                            padding: const EdgeInsets.all(3),
                                                            child: Icon(
                                                              item.needsVote || item.votes.isNotEmpty
                                                                  ? Icons.thumbs_up_down_rounded
                                                                  : Icons.thumbs_up_down_outlined,
                                                              size: inStore ? 17 : 14,
                                                              color: item.needsVote || item.votes.isNotEmpty
                                                                  ? cs.primary
                                                                  : cs.onSurface.withValues(alpha: 0.45),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      if (!inStore || item.needsVote) ...[
                                                        const SizedBox(width: 4),
                                                        InkWell(
                                                          borderRadius: BorderRadius.circular(8),
                                                          onTap: () async {
                                                            if (item.photoUrl != null &&
                                                                item.photoUrl!.isNotEmpty) {
                                                              await showItemPhotoViewer(
                                                                context,
                                                                title: item.name,
                                                                photoUrl: item.photoUrl!,
                                                                onReplace: () async {
                                                                  final p = await pickItemPhotoWithSheet(context);
                                                                  if (p != null) {
                                                                    controller.updateItemPhoto(item.id, p);
                                                                  }
                                                                },
                                                                onRemove: () => controller.updateItemPhoto(item.id, null),
                                                              );
                                                            } else {
                                                              final p = await pickItemPhotoWithSheet(context);
                                                              if (p != null) {
                                                                controller.updateItemPhoto(item.id, p);
                                                              }
                                                            }
                                                          },
                                                          child: Padding(
                                                            padding: const EdgeInsets.all(2),
                                                            child: Icon(
                                                              item.photoUrl != null &&
                                                                      item.photoUrl!.isNotEmpty
                                                                  ? Icons.photo_rounded
                                                                  : Icons.photo_camera_outlined,
                                                              size: 14,
                                                              color: item.photoUrl != null &&
                                                                      item.photoUrl!.isNotEmpty
                                                                  ? cs.primary
                                                                  : cs.onSurface.withValues(alpha: 0.45),
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                  if ((item.needsVote ||
                                                          item.votes.isNotEmpty) &&
                                                      !(item.voteTargetUserId ==
                                                              currentUid &&
                                                          item.voteBy(
                                                                currentUid,
                                                              ) !=
                                                              null)) ...[
                                                    const SizedBox(height: 5),
                                                    Builder(
                                                      builder: (context) {
                                                        final myVote = item.voteBy(
                                                          currentUid,
                                                        );
                                                        final targetId = item.voteTargetUserId;
                                                        final targetName = targetId != null
                                                            ? state.userById(targetId).displayName
                                                            : null;
                                                        final targetVote =
                                                            targetId != null ? item.voteBy(targetId) : null;
                                                        final otherVotes = item.votes.entries
                                                            .where((e) =>
                                                                e.key != currentUid ||
                                                                targetId == null)
                                                            .toList();
                                                        return Wrap(
                                                          spacing: 6,
                                                          runSpacing: 4,
                                                          crossAxisAlignment: WrapCrossAlignment.center,
                                                          children: [
                                                            if (targetId == null ||
                                                                targetVote == null) ...[
                                                              _VoteChip(
                                                                isUp: true,
                                                                count: item.thumbsUpCount,
                                                                selected: myVote == 'up',
                                                                onTap: () => controller
                                                                    .voteOnItem(item.id, 'up'),
                                                              ),
                                                              _VoteChip(
                                                                isUp: false,
                                                                count: item.thumbsDownCount,
                                                                selected: myVote == 'down',
                                                                onTap: () => controller
                                                                    .voteOnItem(item.id, 'down'),
                                                              ),
                                                            ],
                                                            if (targetName != null && targetVote == null)
                                                              Text(
                                                                targetId == currentUid
                                                                    ? '⏳ Ton avis est demandé'
                                                                    : '⏳ Avis de $targetName',
                                                                style: TextStyle(
                                                                  fontSize: 10.5,
                                                                  fontWeight: FontWeight.w700,
                                                                  color: AppColors.warning,
                                                                ),
                                                              )
                                                            else if (otherVotes.isNotEmpty)
                                                              Text(
                                                                otherVotes
                                                                    .map((e) =>
                                                                        '${e.value == 'up' ? '👍' : '👎'} ${state.userById(e.key).displayName}')
                                                                    .join(' · '),
                                                                style: TextStyle(
                                                                  fontSize: 10.5,
                                                                  fontWeight: FontWeight.w600,
                                                                  color: cs.onSurface
                                                                      .withValues(alpha: 0.7),
                                                                ),
                                                              ),
                                                          ],
                                                        );
                                                      },
                                                    ),
                                                  ],
                                                  if (AppUnits.lineTotal(
                                                        item.quantity,
                                                        item.unit,
                                                        item.unitPrice,
                                                      ) !=
                                                      null) ...[
                                                    const SizedBox(height: 3),
                                                    Text(
                                                      AppUnits.formatPrice(
                                                        AppUnits.lineTotal(
                                                          item.quantity,
                                                          item.unit,
                                                          item.unitPrice,
                                                        )!,
                                                      ),
                                                      style: TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight: FontWeight.w800,
                                                        color: cs.primary,
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            // Quantité + coche ou +/-
                                            if (inStore)
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 9,
                                                      vertical: 5,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: cs.surfaceContainer,
                                                      borderRadius:
                                                          BorderRadius.circular(10),
                                                    ),
                                                    child: Text(
                                                      AppUnits.formatQtyWithUnit(item.quantity, item.unit),
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        fontWeight: FontWeight.w800,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Container(
                                                    width: 32,
                                                    height: 32,
                                                    decoration: BoxDecoration(
                                                      shape: BoxShape.circle,
                                                      border: Border.all(
                                                        color: catColor,
                                                        width: 2.2,
                                                      ),
                                                    ),
                                                    child: Icon(
                                                      Icons.check_rounded,
                                                      size: 16,
                                                      color: catColor.withValues(
                                                        alpha: 0.55,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              )
                                            else
                                              Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.end,
                                                children: [
                                                  Container(
                                                    decoration: BoxDecoration(
                                                      color: cs.surfaceContainer,
                                                      borderRadius:
                                                          BorderRadius.circular(10),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        InkWell(
                                                          onTap: () => controller
                                                              .updateItemQuantity(
                                                            item.id,
                                                            -AppUnits.stepFor(item.unit),
                                                          ),
                                                          borderRadius:
                                                              BorderRadius.circular(10),
                                                          child: const Padding(
                                                            padding: EdgeInsets.all(8),
                                                            child: Icon(
                                                              Icons.remove_rounded,
                                                              size: 17,
                                                            ),
                                                          ),
                                                        ),
                                                        Padding(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                            horizontal: 3,
                                                          ),
                                                          child: Text(
                                                            AppUnits.formatQtyWithUnit(item.quantity, item.unit),
                                                            style: const TextStyle(
                                                              fontSize: 12.5,
                                                              fontWeight: FontWeight.w700,
                                                            ),
                                                          ),
                                                        ),
                                                        InkWell(
                                                          onTap: () => controller
                                                              .updateItemQuantity(
                                                            item.id,
                                                            AppUnits.stepFor(item.unit),
                                                          ),
                                                          borderRadius:
                                                              BorderRadius.circular(10),
                                                          child: const Padding(
                                                            padding: EdgeInsets.all(8),
                                                            child: Icon(
                                                              Icons.add_rounded,
                                                              size: 17,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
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

        // BOUTON PILULE FLOTTANT CENTRÉ : + Article | Panier (X)
        Positioned(
          bottom: 16,
          left: 0,
          right: 0,
          child: Center(
            child: Material(
              elevation: 10,
              shadowColor: Colors.black.withValues(alpha: 0.35),
              color: cs.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
                side: BorderSide(color: cs.outline.withValues(alpha: 0.85)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _openQuickAddSheet(context),
                      icon: const Icon(Icons.add_rounded, size: 19),
                      label: const Text(
                        'Article',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 11,
                        ),
                        shape: const StadiumBorder(),
                      ),
                    ),
                    const SizedBox(width: 4),
                    TextButton.icon(
                      onPressed: () => _openCartSheet(context),
                      icon: Icon(
                        Icons.shopping_basket_rounded,
                        size: 17,
                        color: checked.isNotEmpty ? cs.primary : cs.onSurface,
                      ),
                      label: Text(
                        'Panier (${checked.length})',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        shape: const StadiumBorder(),
                      ),
                    ),
                    if (state.canUndoDelete) ...[
                      const SizedBox(width: 2),
                      Tooltip(
                        message: state.lastDeletedItemName != null
                            ? 'Annuler la suppression de « ${state.lastDeletedItemName} »'
                            : 'Annuler la dernière suppression',
                        child: IconButton.filledTonal(
                          onPressed: controller.undoLastRemoveItem,
                          icon: const Icon(Icons.undo_rounded, size: 19),
                          style: IconButton.styleFrom(
                            padding: const EdgeInsets.all(10),
                            minimumSize: const Size(40, 40),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _VoteChip extends StatelessWidget {
  const _VoteChip({
    required this.isUp,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final bool isUp;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isUp ? AppColors.primary : AppColors.danger;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.2) : color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? color : color.withValues(alpha: 0.35),
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isUp ? Icons.thumb_up_rounded : Icons.thumb_down_rounded,
              size: 12.5,
              color: color,
            ),
            if (count > 0) ...[
              const SizedBox(width: 4),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProgressRing extends StatelessWidget {
  const _ProgressRing({
    required this.progress,
    required this.color,
    required this.trackColor,
    this.size = 54,
  });

  final double progress;
  final Color color;
  final Color trackColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RingPainter(
              progress: value,
              color: color,
              trackColor: trackColor,
            ),
            child: Center(
              child: Text(
                '${(value * 100).round()}%',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  final double progress;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = 5.5;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - stroke) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(center, radius, trackPaint);

    final progressPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

class _AvatarStack extends StatelessWidget {
  const _AvatarStack({required this.users});

  final List<dynamic> users;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final width = 26.0 + (math.max(0, users.length - 1) * 18.0);
    return SizedBox(
      width: width,
      height: 28,
      child: Stack(
        children: [
          for (var i = 0; i < users.length; i++)
            Positioned(
              left: i * 18.0,
              child: Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.fromHex(users[i].colorHex).withValues(alpha: 0.25),
                  shape: BoxShape.circle,
                  border: Border.all(color: cs.surface, width: 2),
                ),
                child: Text(
                  users[i].initials,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppColors.fromHex(users[i].colorHex),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RayonPill extends StatelessWidget {
  const _RayonPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.accentColor,
    required this.onTap,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final int count;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: selected ? cs.primary : cs.surface,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? cs.primary : cs.outline.withValues(alpha: 0.75),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: selected ? cs.onPrimary : accentColor,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? cs.onPrimary : cs.onSurface,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? cs.onPrimary.withValues(alpha: 0.8)
                      : cs.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sheet de sélection depuis le catalogue "Articles" :
/// 1. Sélectionnez un article (recherche, filtre Favoris / Plus achetés / Tous)
/// 2. Choisissez sa quantité avec gros boutons stables (- / +) + unité
/// 3. Validez en 1 tap !
class _QuickAddSheet extends ConsumerStatefulWidget {
  const _QuickAddSheet({
    this.isEventContext = false,
    this.preferredCategoryId,
    this.preferredStore,
  });

  final bool isEventContext;
  final String? preferredCategoryId;
  final String? preferredStore;

  @override
  ConsumerState<_QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends ConsumerState<_QuickAddSheet> {
  final _ctrl = TextEditingController();
  String _query = '';
  int _tab = 0; // 0 = Tous, 1 = Favoris, 2 = Plus achetés
  String? _selectedRayonId;
  Product? _selectedProduct;
  final Set<String> _collapsedCatIds = {};
  double _qty = 1;
  String _unit = 'pièce';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _selectProduct(Product p) {
    setState(() {
      _selectedProduct = p;
      _qty = 1;
      _unit = p.defaultUnit;
    });
  }

  void _confirmAdd() {
    final p = _selectedProduct;
    if (p == null) return;
    final addedQty = _qty;
    final addedUnit = _unit;
    final targetCatId = (widget.isEventContext && widget.preferredCategoryId != null)
        ? widget.preferredCategoryId!
        : p.defaultCategoryId;
    ref.read(shoppingControllerProvider.notifier).addItem(
          productId: p.id,
          name: p.name,
          categoryId: targetCatId,
          quantity: addedQty,
          unit: addedUnit,
          store: widget.preferredStore ?? p.defaultStore,
        );
    setState(() {
      _selectedProduct = null;
      _qty = 1;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 1100),
          content: Text(
            '« ${p.name} » (${AppUnits.formatQtyWithUnit(addedQty, addedUnit)}) ajouté',
          ),
        ),
      );
  }

  void _openCreateInCatalog(String initialName) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: true,
      showDragHandle: true,
      builder: (_) => ArticleCreatorSheet(
        initialName: initialName,
        isEventContext: widget.isEventContext,
        initialCategoryId: widget.preferredCategoryId,
        onSaved: (created) {
          if (!mounted) return;
          setState(() {
            _selectedProduct = created;
            _unit = created.defaultUnit;
            _qty = 1;
            _ctrl.clear();
            _query = '';
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(shoppingControllerProvider);
    final cs = Theme.of(context).colorScheme;
    final activeNames =
        state.uncheckedItems.map((i) => i.name.toLowerCase()).toSet();

    List<Product> pool;
    if (_tab == 1) {
      pool = state.favoriteProducts;
    } else if (_tab == 2) {
      pool = state.mostPurchasedProducts;
    } else {
      pool = [...state.snapshot.products]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }

    final q = _query.trim().toLowerCase();
    final baseShown = q.isEmpty
        ? pool
        : state.snapshot.products
            .where((p) => p.name.toLowerCase().contains(q))
            .toList();
    final aisleCats = state.sortedCategories
        .where((c) => c.kind == CategoryKind.aisle)
        .toList();
    if (_selectedRayonId != null &&
        !aisleCats.any((c) => c.id == _selectedRayonId)) {
      _selectedRayonId = null;
    }
    final shown = _selectedRayonId == null
        ? baseShown
        : baseShown
            .where((p) => p.defaultCategoryId == _selectedRayonId)
            .toList();

    final exactExists = q.isNotEmpty &&
        state.snapshot.products.any((p) => p.name.toLowerCase() == q);
    final mq = MediaQuery.of(context);
    final keyboardOpen = mq.viewInsets.bottom > 80;
    final availableHeight = math.max(
      180.0,
      mq.size.height - mq.viewInsets.bottom - mq.padding.top - 16,
    );
    final sheetHeight = math.min(
      mq.size.height * (keyboardOpen ? 0.9 : 0.74),
      availableHeight,
    );

    return SafeArea(
      top: false,
      bottom: !keyboardOpen,
      child: Padding(
        padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
        child: SizedBox(
          height: sheetHeight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Choisir un article',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _openCreateInCatalog(_ctrl.text.trim()),
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 17),
                      label: const Text('Créer'),
                    ),
                    IconButton(
                      tooltip: 'Baisser / Fermer',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 26),
                    ),
                  ],
                ),
                SizedBox(height: keyboardOpen ? 6 : 8),
                TextField(
                  controller: _ctrl,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Rechercher dans mes articles…',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                  ),
                ),
                SizedBox(height: keyboardOpen ? 6 : 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: Text(
                          'Tous (${state.snapshot.products.length})',
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: _tab == 0 && _selectedRayonId == null,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() {
                          _tab = 0;
                          _selectedRayonId = null;
                        }),
                      ),
                      const SizedBox(width: 6),
                      ChoiceChip(
                        label: Text(
                          'Favoris (${state.favoriteProducts.length})',
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: _tab == 1,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _tab = 1),
                      ),
                      const SizedBox(width: 6),
                      ChoiceChip(
                        label: const Text('Top achats', style: TextStyle(fontSize: 12)),
                        selected: _tab == 2,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _tab = 2),
                      ),
                    ],
                  ),
                ),
                if (aisleCats.isNotEmpty && !(keyboardOpen && q.isNotEmpty)) ...[
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: keyboardOpen ? 56 : 84),
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: aisleCats.map((cat) {
                          final count = baseShown
                              .where((p) => p.defaultCategoryId == cat.id)
                              .length;
                          final selected = _selectedRayonId == cat.id;
                          final color = AppColors.fromHex(cat.colorHex);
                          return ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            avatar: Icon(
                              cat.iconData,
                              size: 13.5,
                              color: selected ? cs.onPrimary : color,
                            ),
                            label: Text(
                              count > 0 ? '${cat.name} ($count)' : cat.name,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            selected: selected,
                            selectedColor: cs.primary,
                            labelStyle: TextStyle(
                              fontSize: 11.5,
                              color: selected ? cs.onPrimary : cs.onSurface,
                            ),
                            onSelected: (_) => setState(() {
                              _selectedRayonId = selected ? null : cat.id;
                            }),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              if (q.isNotEmpty && !exactExists) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _openCreateInCatalog(_ctrl.text.trim()),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(
                      widget.isEventContext
                          ? 'Créer « ${_ctrl.text.trim()} » (choisir sa personne)'
                          : 'Créer « ${_ctrl.text.trim()} » (choisir son rayon)',
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Expanded(
                child: shown.isEmpty
                    ? Center(
                        child: Text(
                          'Aucun article trouvé.\nAppuyez sur « Créer » pour l’ajouter.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      )
                    : Builder(
                        builder: (context) {
                          final grouped = <String, List<Product>>{};
                          for (final p in shown) {
                            grouped
                                .putIfAbsent(p.defaultCategoryId, () => [])
                                .add(p);
                          }
                          final orderedCats = state.sortedCategories
                              .where((c) => (grouped[c.id]?.isNotEmpty ?? false))
                              .toList();
                          final allCollapsed = orderedCats.isNotEmpty &&
                              orderedCats.every(
                                (c) => _collapsedCatIds.contains(c.id),
                              );

                          return ListView(
                            physics: const ClampingScrollPhysics(),
                            children: [
                              if (orderedCats.length > 1)
                                CollapseAllSectionsRow(
                                  allCollapsed: allCollapsed,
                                  onToggleAll: () => setState(() {
                                    if (allCollapsed) {
                                      _collapsedCatIds.removeAll(
                                        orderedCats.map((c) => c.id),
                                      );
                                    } else {
                                      _collapsedCatIds.addAll(
                                        orderedCats.map((c) => c.id),
                                      );
                                    }
                                  }),
                                ),
                              for (final cat in orderedCats) ...[
                                CategorySectionHeader(
                                  category: cat,
                                  count: grouped[cat.id]!.length,
                                  isCollapsed: _collapsedCatIds.contains(cat.id),
                                  onToggle: () => setState(() {
                                    if (_collapsedCatIds.contains(cat.id)) {
                                      _collapsedCatIds.remove(cat.id);
                                    } else {
                                      _collapsedCatIds.add(cat.id);
                                    }
                                  }),
                                ),
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 200),
                                  curve: Curves.easeOutCubic,
                                  alignment: Alignment.topCenter,
                                  child: _collapsedCatIds.contains(cat.id)
                                      ? const SizedBox.shrink()
                                      : Column(
                                          children: [
                                            for (final p in grouped[cat.id]!)
                                              Builder(
                                                builder: (context) {
                                                  final color = AppColors.fromHex(cat.colorHex);
                                                  final isSelected = _selectedProduct?.id == p.id;
                                                  final inList = activeNames.contains(p.name.toLowerCase());

                                                  return Padding(
                                                    padding: const EdgeInsets.only(bottom: 6),
                                                    child: Material(
                                                      color: isSelected
                                                          ? cs.primaryContainer.withValues(alpha: 0.7)
                                                          : cs.surfaceContainer.withValues(alpha: 0.6),
                                                      shape: RoundedRectangleBorder(
                                                        borderRadius: BorderRadius.circular(14),
                                                        side: BorderSide(
                                                          color: isSelected
                                                              ? cs.primary
                                                              : cs.outline.withValues(alpha: 0.5),
                                                          width: isSelected ? 1.5 : 1,
                                                        ),
                                                      ),
                                                      clipBehavior: Clip.antiAlias,
                                                      child: InkWell(
                                                        onTap: () => _selectProduct(p),
                                                        child: Padding(
                                                          padding: const EdgeInsets.symmetric(
                                                            horizontal: 12,
                                                            vertical: 10,
                                                          ),
                                                          child: Row(
                                                            children: [
                                                              Container(
                                                                width: 34,
                                                                height: 34,
                                                                decoration: BoxDecoration(
                                                                  color: color.withValues(alpha: 0.16),
                                                                  borderRadius: BorderRadius.circular(10),
                                                                ),
                                                                child: p.iconEmoji != null &&
                                                                        p.iconEmoji!.isNotEmpty
                                                                    ? Center(
                                                                        child: Text(
                                                                          p.iconEmoji!,
                                                                          style: const TextStyle(
                                                                            fontSize: 18,
                                                                          ),
                                                                        ),
                                                                      )
                                                                    : Icon(cat.iconData, size: 17, color: color),
                                                              ),
                                                              const SizedBox(width: 10),
                                                              Expanded(
                                                                child: Column(
                                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                                  children: [
                                                                    Row(
                                                                      children: [
                                                                        Flexible(
                                                                          child: Text(
                                                                            p.name,
                                                                            style: const TextStyle(
                                                                              fontSize: 14.5,
                                                                              fontWeight: FontWeight.w600,
                                                                            ),
                                                                            overflow: TextOverflow.ellipsis,
                                                                          ),
                                                                        ),
                                                                        if (p.isFavorite) ...[
                                                                          const SizedBox(width: 4),
                                                                          const Icon(
                                                                            Icons.star_rounded,
                                                                            size: 13,
                                                                            color: AppColors.warning,
                                                                          ),
                                                                        ],
                                                                      ],
                                                                    ),
                                                                    if (p.brand != null && p.brand!.isNotEmpty)
                                                                      Text(
                                                                        p.brand!,
                                                                        style: TextStyle(
                                                                          fontSize: 11.5,
                                                                          color: cs.onSurface.withValues(alpha: 0.6),
                                                                        ),
                                                                      ),
                                                                  ],
                                                                ),
                                                              ),
                                                              if (p.defaultPrice != null) ...[
                                                                Text(
                                                                  AppUnits.formatPrice(p.defaultPrice!),
                                                                  style: TextStyle(
                                                                    fontSize: 11.5,
                                                                    fontWeight: FontWeight.w700,
                                                                    color: cs.primary,
                                                                  ),
                                                                ),
                                                                const SizedBox(width: 6),
                                                              ],
                                                              if (inList)
                                                                Container(
                                                                  padding: const EdgeInsets.symmetric(
                                                                    horizontal: 8,
                                                                    vertical: 3,
                                                                  ),
                                                                  decoration: BoxDecoration(
                                                                    color: cs.primary.withValues(alpha: 0.15),
                                                                    borderRadius: BorderRadius.circular(8),
                                                                  ),
                                                                  child: Text(
                                                                    'Ajouté',
                                                                    style: TextStyle(
                                                                      fontSize: 10.5,
                                                                      fontWeight: FontWeight.w700,
                                                                      color: cs.primary,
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
                                          ],
                                        ),
                                ),
                              ],
                            ],
                          );
                        },
                      ),
              ),

              // Barre fixe en bas pour choisir la QUANTITÉ de l'article sélectionné
              if (_selectedProduct != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainer,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: cs.primary.withValues(alpha: 0.5)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _selectedProduct!.name,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Material(
                            color: cs.surface,
                            borderRadius: BorderRadius.circular(12),
                            clipBehavior: Clip.antiAlias,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                InkWell(
                                  onTap: () {
                                    final step = AppUnits.stepFor(_unit);
                                    setState(() => _qty = (_qty - step).clamp(step, 9999));
                                  },
                                  child: const SizedBox(
                                    width: 44,
                                    height: 44,
                                    child: Icon(Icons.remove_rounded, size: 20),
                                  ),
                                ),
                                Container(
                                  constraints: const BoxConstraints(minWidth: 38),
                                  alignment: Alignment.center,
                                  child: Text(
                                    AppUnits.formatQuantity(_qty),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                InkWell(
                                  onTap: () {
                                    final step = AppUnits.stepFor(_unit);
                                    setState(() => _qty += step);
                                  },
                                  child: const SizedBox(
                                    width: 44,
                                    height: 44,
                                    child: Icon(Icons.add_rounded, size: 20),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: SizedBox(
                              height: 38,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: AppUnits.all.length,
                                separatorBuilder: (_, _) => const SizedBox(width: 6),
                                itemBuilder: (_, i) {
                                  final u = AppUnits.all[i];
                                  return ChoiceChip(
                                    label: Text(u, style: const TextStyle(fontSize: 12)),
                                    selected: u == _unit,
                                    visualDensity: VisualDensity.compact,
                                    onSelected: (_) => setState(() {
                                      _unit = u;
                                      _qty = u == 'g' || u == 'cL' ? 250 : 1;
                                    }),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _confirmAdd,
                          icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                          label: Text(
                            'Ajouter ${AppUnits.formatQtyWithUnit(_qty, _unit)}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
    );
  }
}

/// Sheet du panier ("Déjà dans le panier") accessible depuis la pilule flottante.
class _CartSheet extends ConsumerWidget {
  const _CartSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(shoppingControllerProvider);
    final controller = ref.read(shoppingControllerProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final checked = state.checkedItems;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Déjà dans le panier (${checked.length})',
                  style: Theme.of(context).textTheme.titleLarge,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (checked.isNotEmpty)
                TextButton(
                  onPressed: () {
                    controller.uncheckAllInActiveList();
                    Navigator.pop(context);
                  },
                  child: const Text('Tout remettre'),
                ),
              IconButton(
                tooltip: 'Baisser / Fermer',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 26),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (checked.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  'Aucun article coché pour le moment.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 360),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: checked.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, index) {
                  final item = checked[index];
                  return Material(
                    color: cs.surfaceContainer,
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => controller.toggleItemChecked(item.id),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              size: 20,
                              color: cs.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                item.name,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  decoration: TextDecoration.lineThrough,
                                  color: cs.onSurface.withValues(alpha: 0.6),
                                ),
                              ),
                            ),
                            Text(
                              AppUnits.formatQtyWithUnit(item.quantity, item.unit),
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurface.withValues(alpha: 0.55),
                              ),
                            ),
                            const SizedBox(width: 8),
                            MemberBadge(
                              user: state.userById(
                                item.checkedByUserId ?? item.addedByUserId,
                              ),
                              compact: true,
                              showName: false,
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              Icons.undo_rounded,
                              size: 16,
                              color: cs.onSurface.withValues(alpha: 0.6),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          if (checked.isNotEmpty && state.activeListEstimatedTotal != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: cs.primaryContainer.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: cs.primary.withValues(alpha: 0.35)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Dans le panier',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: cs.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                      Text(
                        AppUnits.formatPrice(state.activeListCheckedTotal ?? 0),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: cs.primary,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Total liste (${state.activeListPricedCount}/${state.activeListItems.length} chiffrés)',
                        style: TextStyle(
                          fontSize: 11,
                          color: cs.onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                      Text(
                        AppUnits.formatPrice(state.activeListEstimatedTotal!),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
          ),
        ),
      ),
    );
  }
}
