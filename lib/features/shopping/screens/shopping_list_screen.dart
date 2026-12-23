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
  final Set<String> _collapsedCategoryIds = {};
  final Set<String> _animatingOutIds = {};
  ShoppingViewMode? _lastWakelockMode;
  bool _listsBarLocked = false;
  static const _listsBarLockKey = 'smartpanier_lists_bar_locked_v1';

  @override
  void initState() {
    super.initState();
    _loadListsBarLock();
  }

  Future<void> _loadListsBarLock() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _listsBarLocked = prefs.getBool(_listsBarLockKey) ?? false);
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
        onSave: ({
          required name,
          required categoryId,
          required quantity,
          required unit,
          brand,
          unitPrice,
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
          final existingNames = sheetRef
              .watch(shoppingControllerProvider)
              .snapshot
              .categories
              .where((c) => c.kind == CategoryKind.person)
              .map((c) => c.name.trim().toLowerCase())
              .toSet();
          final suggestions = ShoppingCategory.suggestions
              .where((s) => s.kind == CategoryKind.person)
              .toList();
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ajouter une personne',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pour regrouper vos idées cadeaux ou achats par personne dans cette liste.',
                    style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(fontSize: 12.5),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: suggestions.map((s) {
                      final added = existingNames.contains(s.name.toLowerCase());
                      final c = AppColors.fromHex(s.colorHex);
                      return ActionChip(
                        avatar: Icon(
                          added ? Icons.check_circle_rounded : ShoppingCategory.iconForName(s.iconName),
                          size: 16,
                          color: added ? Theme.of(ctx).colorScheme.primary : c,
                        ),
                        label: Text(s.name),
                        onPressed: added
                            ? null
                            : () => controller.addCustomCategory(
                                  name: s.name,
                                  iconName: s.iconName,
                                  colorHex: s.colorHex,
                                  kind: CategoryKind.person,
                                ),
                      );
                    }).toList(),
                  ),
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

  void _openQuickAddSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      showDragHandle: false,
      builder: (_) => const _QuickAddSheet(),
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

    _syncWakelock(state.mode);

    final unchecked = state.uncheckedItems;
    final checked = state.checkedItems;
    final total = unchecked.length + checked.length;
    final isEventList = list?.isEvent ?? false;
    final usedCatIds = unchecked.map((i) => i.categoryId).toSet();
    final categories = state.sortedCategories.where((c) {
      if (usedCatIds.contains(c.id)) return true;
      return isEventList ? c.kind == CategoryKind.person : c.kind == CategoryKind.aisle;
    }).toList();
    final voteRequestedItems =
        unchecked.where((i) => i.needsVote || i.votes.isNotEmpty).toList();

    // Filtre actif selon l'onglet rayon
    final filteredItems = _selectedCategoryId == 'all'
        ? unchecked
        : unchecked.where((i) => i.categoryId == _selectedCategoryId).toList();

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

            // Barre horizontale scrollable des listes + bouton cadenas (anti-glissement)
            if (state.activeLists.length > 1)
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
                  ],
                ),
              ),

            // CARTE HERO avec anneau de progression, couleur de liste & avatars du foyer
            Builder(
              builder: (context) {
                final accent = list?.colorHex != null
                    ? AppColors.fromHex(list!.colorHex!, fallback: cs.primary)
                    : cs.primary;
                return Padding(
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
            );
              },
            ),

            // Bandeau "À valider" pour les ajouts faits par un profil Enfant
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
                      Row(
                        children: [
                          const Icon(
                            Icons.hourglass_top_rounded,
                            size: 16,
                            color: AppColors.warning,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            state.canCurrentUserApprove
                                ? 'À valider (${state.pendingApprovalItems.length})'
                                : 'En attente de validation (${state.pendingApprovalItems.length})',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.warning,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (final pItem in state.pendingApprovalItems)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              MemberBadge(
                                user: state.userById(pItem.addedByUserId),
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
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Refuser',
                                  onPressed: () => controller.rejectItem(pItem.id),
                                  icon: const Icon(
                                    Icons.thumb_down_rounded,
                                    size: 19,
                                    color: AppColors.danger,
                                  ),
                                ),
                                IconButton.filledTonal(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Valider',
                                  style: IconButton.styleFrom(
                                    backgroundColor:
                                        AppColors.primary.withValues(alpha: 0.16),
                                  ),
                                  onPressed: () => controller.approveItem(pItem.id),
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

            // Bandeau "Avis demandés (👍 / 👎)" pour les validations collaboratives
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
                      Row(
                        children: [
                          Icon(
                            Icons.thumbs_up_down_rounded,
                            size: 16,
                            color: cs.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Avis demandés (${voteRequestedItems.length})',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: cs.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (final vItem in voteRequestedItems)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  vItem.name,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              _VoteChip(
                                isUp: true,
                                count: vItem.thumbsUpCount,
                                selected:
                                    vItem.voteBy(state.snapshot.currentUserId) == 'up',
                                onTap: () => controller.voteOnItem(vItem.id, 'up'),
                              ),
                              const SizedBox(width: 6),
                              _VoteChip(
                                isUp: false,
                                count: vItem.thumbsDownCount,
                                selected:
                                    vItem.voteBy(state.snapshot.currentUserId) == 'down',
                                onTap: () => controller.voteOnItem(vItem.id, 'down'),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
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
                    count: unchecked.length,
                    selected: _selectedCategoryId == 'all',
                    accentColor: cs.primary,
                    onTap: () => setState(() => _selectedCategoryId = 'all'),
                  ),
                  for (final cat in categories)
                    Builder(
                      builder: (context) {
                        final count = unchecked
                            .where((i) => i.categoryId == cat.id)
                            .length;
                        if (count == 0 && _selectedCategoryId != cat.id) {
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

                            return ListView(
                              padding: const EdgeInsets.fromLTRB(16, 2, 16, 100),
                              children: [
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
                                                    : Icon(
                                                        cat.iconData,
                                                        color: catColor,
                                                        size: inStore ? 24 : 22,
                                                      ),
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
                                                            if (item.brand != null &&
                                                                item.brand!.isNotEmpty)
                                                              item.brand!,
                                                            if (item.note != null &&
                                                                item.note!.isNotEmpty)
                                                              item.note!,
                                                            if ((item.brand == null ||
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
                                                      if (!inStore) ...[
                                                        const SizedBox(width: 4),
                                                        Tooltip(
                                                          message: item.needsVote
                                                              ? 'Retirer la demande d’avis'
                                                              : 'Demander l’avis (👍 / 👎)',
                                                          child: InkWell(
                                                            borderRadius: BorderRadius.circular(8),
                                                            onTap: () {
                                                              final next = !item.needsVote;
                                                              controller.toggleItemNeedsVote(item.id, next);
                                                              ScaffoldMessenger.of(context).showSnackBar(
                                                                SnackBar(
                                                                  content: Text(
                                                                    next
                                                                        ? 'Avis demandé sur « ${item.name} » (👍 / 👎)'
                                                                        : 'Demande d’avis retirée',
                                                                  ),
                                                                  duration: const Duration(seconds: 2),
                                                                ),
                                                              );
                                                            },
                                                            child: Padding(
                                                              padding: const EdgeInsets.all(2),
                                                              child: Icon(
                                                                item.needsVote || item.votes.isNotEmpty
                                                                    ? Icons.thumbs_up_down_rounded
                                                                    : Icons.thumbs_up_down_outlined,
                                                                size: 14,
                                                                color: item.needsVote || item.votes.isNotEmpty
                                                                    ? cs.primary
                                                                    : cs.onSurface.withValues(alpha: 0.45),
                                                              ),
                                                            ),
                                                          ),
                                                        ),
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
                                                  if (item.needsVote || item.votes.isNotEmpty) ...[
                                                    const SizedBox(height: 5),
                                                    Builder(
                                                      builder: (context) {
                                                        final myVote = item.voteBy(
                                                          state.snapshot.currentUserId,
                                                        );
                                                        return Wrap(
                                                          spacing: 6,
                                                          runSpacing: 4,
                                                          crossAxisAlignment: WrapCrossAlignment.center,
                                                          children: [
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
                                                            if (item.votes.isNotEmpty)
                                                              Text(
                                                                item.votes.entries
                                                                    .map((e) =>
                                                                        '${e.value == 'up' ? '👍' : '👎'} ${state.userById(e.key).displayName}')
                                                                    .join(' · '),
                                                                style: TextStyle(
                                                                  fontSize: 10.5,
                                                                  color: cs.onSurface
                                                                      .withValues(alpha: 0.65),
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
  const _QuickAddSheet();

  @override
  ConsumerState<_QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends ConsumerState<_QuickAddSheet> {
  final _ctrl = TextEditingController();
  String _query = '';
  int _tab = 0; // 0 = Tous, 1 = Favoris, 2 = Plus achetés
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
    ref.read(shoppingControllerProvider.notifier).addItem(
          productId: p.id,
          name: p.name,
          categoryId: p.defaultCategoryId,
          quantity: _qty,
          unit: _unit,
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
          content: Text('« ${p.name} » (${AppUnits.formatQtyWithUnit(_qty, _unit)}) ajouté'),
        ),
      );
  }

  void _openCreateInCatalog(String initialName) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      showDragHandle: false,
      builder: (_) => ArticleCreatorSheet(
        initialName: initialName,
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
    final shown = q.isEmpty
        ? pool
        : state.snapshot.products
            .where((p) => p.name.toLowerCase().contains(q))
            .toList();

    final exactExists = q.isNotEmpty &&
        state.snapshot.products.any((p) => p.name.toLowerCase() == q);

    return SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: Padding(
          padding: EdgeInsets.only(
            left: 18,
            right: 18,
            top: 14,
            bottom: MediaQuery.of(context).viewInsets.bottom + 14,
          ),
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
                    tooltip: 'Fermer',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _ctrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  hintText: 'Rechercher dans mes articles…',
                  prefixIcon: Icon(Icons.search_rounded, size: 20),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  ChoiceChip(
                    label: Text('Tous (${state.snapshot.products.length})', style: const TextStyle(fontSize: 12)),
                    selected: _tab == 0,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _tab = 0),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text('Favoris (${state.favoriteProducts.length})', style: const TextStyle(fontSize: 12)),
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
              if (q.isNotEmpty && !exactExists) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _openCreateInCatalog(_ctrl.text.trim()),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text('Créer « ${_ctrl.text.trim()} » (choisir sa catégorie)'),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Expanded(
                child: shown.isEmpty
                    ? Center(
                        child: Text(
                          'Aucun article trouvé.\nAppuyez sur « Créer » pour l’ajouter avec sa catégorie.',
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

                          return ListView(
                            physics: const ClampingScrollPhysics(),
                            children: [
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
                                                                child: Icon(cat.iconData, size: 17, color: color),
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

    return Padding(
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
    );
  }
}
