import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/calendar_export.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/shopping_list.dart';
import '../../shopping/state/shopping_controller.dart';
import '../../shopping/widgets/new_list_sheet.dart';
import '../../shopping/widgets/pdf_export_sheet.dart';

class ListsScreen extends ConsumerWidget {
  const ListsScreen({super.key, required this.onListSelected});

  final VoidCallback onListSelected;

  static const _months = [
    'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin',
    'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.',
  ];

  String _formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

  void _openNewList(BuildContext context, WidgetRef ref) {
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
          if (id != null) {
            onListSelected();
          } else if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Impossible de créer la liste (nom vide ou limite atteinte).'),
              ),
            );
          }
        },
      ),
    );
  }

  Future<bool> _confirmDelete(BuildContext context, ShoppingList list) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer la liste ?'),
        content: Text(
          'La liste « ${list.name} » et tous ses articles seront supprimés définitivement.',
        ),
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
    return result == true;
  }

  void _openScheduleSheet(BuildContext context, WidgetRef ref, ShoppingList list) {
    final controller = ref.read(shoppingControllerProvider.notifier);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Consumer(
        builder: (ctx, sheetRef, _) {
          final current = sheetRef
              .watch(shoppingControllerProvider)
              .snapshot
              .lists
              .firstWhere((l) => l.id == list.id, orElse: () => list);
          return SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.88,
              ),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  6,
                  20,
                  MediaQuery.of(ctx).viewInsets.bottom + 24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                  Text(
                    'Planifier « ${current.name} »',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: current.scheduledDate ?? DateTime.now(),
                              firstDate:
                                  DateTime.now().subtract(const Duration(days: 30)),
                              lastDate:
                                  DateTime.now().add(const Duration(days: 365)),
                            );
                            if (picked != null) {
                              controller.scheduleList(current.id, picked);
                            }
                          },
                          icon: const Icon(Icons.calendar_today_rounded, size: 17),
                          label: Text(
                            current.scheduledDate != null
                                ? 'Date : ${_formatDate(current.scheduledDate!)}'
                                : 'Choisir une date',
                          ),
                        ),
                      ),
                      if (current.scheduledDate != null) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Retirer la date',
                          onPressed: () => controller.scheduleList(current.id, null),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: AppColors.danger,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Type de liste',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontSize: 13.5),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<ShoppingListKind>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ShoppingListKind.shopping,
                        icon: Icon(Icons.shopping_cart_outlined, size: 16),
                        label: Text('Courses'),
                      ),
                      ButtonSegment(
                        value: ShoppingListKind.event,
                        icon: Icon(Icons.card_giftcard_rounded, size: 16),
                        label: Text('Événement'),
                      ),
                    ],
                    selected: {current.kind},
                    onSelectionChanged: (sel) =>
                        controller.updateListKind(current.id, sel.first),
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
                      final selected =
                          current.colorHex?.toUpperCase() == hex.toUpperCase();
                      return GestureDetector(
                        onTap: () => controller.updateListColor(current.id, hex),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: selected
                                ? Border.all(
                                    color: Theme.of(ctx).colorScheme.onSurface,
                                    width: 2.5,
                                  )
                                : Border.all(
                                    color: Colors.black.withValues(alpha: 0.12),
                                  ),
                          ),
                          child: selected
                              ? Icon(
                                  Icons.check_rounded,
                                  size: 14,
                                  color: c.computeLuminance() > 0.55
                                      ? Colors.black87
                                      : Colors.white,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Récurrence',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontSize: 13.5),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ListRecurrence.values.map((rec) {
                      return ChoiceChip(
                        label: Text(rec.label),
                        selected: current.recurrence == rec,
                        onSelected: (_) =>
                            controller.setListRecurrence(current.id, rec),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Ajouter à mon agenda externe',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontSize: 13.5),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final items = sheetRef
                                .read(shoppingControllerProvider)
                                .itemsForList(current.id);
                            final ok = await CalendarExportService.openGoogleCalendar(
                              list: current,
                              items: items,
                            );
                            if (!ok && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Impossible d’ouvrir Google Agenda.'),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.event_available_rounded, size: 17),
                          label: const Text('Google Agenda'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final items = sheetRef
                                .read(shoppingControllerProvider)
                                .itemsForList(current.id);
                            final ok = await CalendarExportService.exportAppleIcs(
                              list: current,
                              items: items,
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    ok
                                        ? 'Fichier .ics prêt pour Apple Calendrier !'
                                        : 'Export .ics non supporté sur cet appareil.',
                                  ),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.apple_rounded, size: 18),
                          label: const Text('Apple / iCloud'),
                        ),
                      ),
                    ],
                  ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(shoppingControllerProvider);
    final controller = ref.read(shoppingControllerProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final activeLists = state.activeLists;
    final archivedLists = state.archivedLists;
    final limits = state.currentUser.entitlements;
    final currentUserId = state.snapshot.currentUserId;

    bool canDelete(ShoppingList list) =>
        !state.isCloudSynced || list.ownerId == currentUserId;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Mes listes'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              visualDensity: VisualDensity.compact,
              label: Text(
                '${activeLists.length}/${limits.maxActiveLists} actives',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openNewList(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nouvelle liste'),
      ),
      body: RefreshIndicator(
        onRefresh: () => controller.refreshFromCloud(showToast: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (activeLists.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Aucune liste active. Créez-en une pour commencer.'),
            )
          else
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: activeLists.length,
              onReorderItem: controller.reorderActiveLists,
              itemBuilder: (context, index) {
                final list = activeLists[index];
                return _ListCard(
                  key: ValueKey('active_list_${list.id}'),
                  list: list,
                  dragIndex: activeLists.length > 1 ? index : null,
                  isSelected: list.id == state.activeList?.id,
                  itemsCount: state.itemsForList(list.id).length,
                  checkedCount:
                      state.itemsForList(list.id).where((i) => i.isChecked).length,
                  dateLabel: list.scheduledDate != null
                      ? _formatDate(list.scheduledDate!)
                      : null,
                  onTap: () {
                    controller.selectList(list.id);
                    onListSelected();
                  },
                  onSchedule: () => _openScheduleSheet(context, ref, list),
                  onComplete: () => controller.completeList(list.id),
                  onToggleArchive: () => controller.toggleArchiveList(list.id),
                  onDelete: canDelete(list)
                      ? () async {
                          if (await _confirmDelete(context, list)) {
                            controller.deleteList(list.id);
                          }
                        }
                      : null,
                );
              },
            ),
          if (archivedLists.isNotEmpty) ...[
            const SizedBox(height: 22),
            Text(
              'ARCHIVÉES',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                color: cs.onSurface.withValues(alpha: 0.5),
              ),
            ),
            const SizedBox(height: 10),
            for (final list in archivedLists)
              _ListCard(
                list: list,
                isSelected: false,
                itemsCount: state.itemsForList(list.id).length,
                checkedCount:
                    state.itemsForList(list.id).where((i) => i.isChecked).length,
                dateLabel: list.scheduledDate != null
                    ? _formatDate(list.scheduledDate!)
                    : null,
                onTap: () {
                  controller.selectList(list.id);
                  onListSelected();
                },
                onSchedule: () => _openScheduleSheet(context, ref, list),
                onToggleArchive: () => controller.toggleArchiveList(list.id),
                onDelete: canDelete(list)
                    ? () async {
                        if (await _confirmDelete(context, list)) {
                          controller.deleteList(list.id);
                        }
                      }
                    : null,
              ),
          ],
        ],
        ),
      ),
    );
  }
}

class _ListCard extends StatelessWidget {
  const _ListCard({
    super.key,
    required this.list,
    this.dragIndex,
    required this.isSelected,
    required this.itemsCount,
    required this.checkedCount,
    this.dateLabel,
    required this.onTap,
    required this.onSchedule,
    this.onComplete,
    required this.onToggleArchive,
    this.onDelete,
  });

  final ShoppingList list;
  final int? dragIndex;
  final bool isSelected;
  final int itemsCount;
  final int checkedCount;
  final String? dateLabel;
  final VoidCallback onTap;
  final VoidCallback onSchedule;
  final VoidCallback? onComplete;
  final VoidCallback onToggleArchive;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasCustomColor = list.colorHex != null;
    final accent = hasCustomColor
        ? AppColors.fromHex(list.colorHex!, fallback: cs.primary)
        : cs.primary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: hasCustomColor
              ? LinearGradient(
                  colors: [
                    accent.withValues(alpha: isDark ? 0.22 : 0.14),
                    accent.withValues(alpha: isDark ? 0.07 : 0.05),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: hasCustomColor ? null : cs.surface.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected
                ? accent
                : (hasCustomColor
                    ? accent.withValues(alpha: 0.5)
                    : cs.outline.withValues(alpha: 0.75)),
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: hasCustomColor
                              ? accent.withValues(alpha: 0.22)
                              : (list.isShared
                                  ? cs.primaryContainer
                                  : cs.surfaceContainer),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          list.isEvent
                              ? Icons.card_giftcard_rounded
                              : (list.isShared
                                  ? Icons.group_rounded
                                  : Icons.lock_outline_rounded),
                          size: 18,
                          color: list.colorHex != null
                              ? accent
                              : (list.isShared
                                  ? cs.primary
                                  : cs.onSurface.withValues(alpha: 0.7)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              list.name,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: list.isArchived
                                    ? cs.onSurface.withValues(alpha: 0.6)
                                    : cs.onSurface,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              [
                                if (list.isEvent) 'Événement',
                                '$checkedCount/$itemsCount article${itemsCount > 1 ? 's' : ''}',
                                ?dateLabel,
                                if (list.isRecurring) list.recurrence.shortLabel,
                              ].join(' • '),
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurface.withValues(alpha: 0.65),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (dragIndex != null)
                        ReorderableDragStartListener(
                          index: dragIndex!,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 6, right: 2, top: 6, bottom: 6),
                            child: Icon(
                              Icons.drag_handle_rounded,
                              size: 22,
                              color: cs.onSurface.withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      IconButton(
                        tooltip: 'Imprimer / Partager PDF',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.picture_as_pdf_outlined,
                          size: 18,
                          color: cs.onSurface.withValues(alpha: 0.65),
                        ),
                        onPressed: () => showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => PdfExportSheet(list: list),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Planifier / Récurrence',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          list.isRecurring
                              ? Icons.repeat_rounded
                              : Icons.calendar_today_outlined,
                          size: 18,
                          color: (dateLabel != null || list.isRecurring)
                              ? cs.primary
                              : cs.onSurface.withValues(alpha: 0.6),
                        ),
                        onPressed: onSchedule,
                      ),
                      if (!list.isArchived && onComplete != null)
                        IconButton(
                          tooltip: 'Terminer les courses',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.task_alt_rounded,
                            size: 20,
                            color: cs.primary,
                          ),
                          onPressed: onComplete,
                        ),
                      if (list.isArchived)
                        IconButton(
                          tooltip: 'Restaurer',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.unarchive_outlined,
                            size: 20,
                            color: cs.onSurface.withValues(alpha: 0.65),
                          ),
                          onPressed: onToggleArchive,
                        ),
                      if (onDelete != null)
                        IconButton(
                          tooltip: 'Supprimer',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                            color: AppColors.danger.withValues(alpha: 0.85),
                          ),
                          onPressed: onDelete,
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }
}
