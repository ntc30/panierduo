import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/calendar_export.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/shopping_list.dart';
import '../../shopping/state/shopping_controller.dart';

enum _AgendaViewMode { week, month, upcoming }

/// Onglet dédié "Agenda" : 3 vues (Semaine, Mois, À venir), barre des listes
/// horizontale (appui long pour glisser), tap sur un jour et récurrences visibles.
class AgendaScreen extends ConsumerStatefulWidget {
  const AgendaScreen({super.key, required this.onOpenList});

  final VoidCallback onOpenList;

  @override
  ConsumerState<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends ConsumerState<AgendaScreen> {
  _AgendaViewMode _viewMode = _AgendaViewMode.week;
  DateTime _weekStart = _mondayOf(DateTime.now());
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _selectedDay = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );

  static DateTime _mondayOf(DateTime d) {
    final clean = DateTime(d.year, d.month, d.day);
    return clean.subtract(Duration(days: clean.weekday - 1));
  }

  static bool _isSameDay(DateTime? a, DateTime b) {
    if (a == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static bool _occursOnDay(ShoppingList list, DateTime day) {
    final start = list.scheduledDate;
    if (start == null) return false;
    final cleanStart = DateTime(start.year, start.month, start.day);
    final cleanDay = DateTime(day.year, day.month, day.day);
    if (_isSameDay(cleanStart, cleanDay)) return true;
    if (!list.isRecurring || cleanDay.isBefore(cleanStart)) return false;

    final diffDays = cleanDay.difference(cleanStart).inDays;
    switch (list.recurrence) {
      case ListRecurrence.none:
        return false;
      case ListRecurrence.daily:
        return true;
      case ListRecurrence.weekly:
        return diffDays % 7 == 0;
      case ListRecurrence.biweekly:
        return diffDays % 14 == 0;
      case ListRecurrence.monthly:
        final lastDayOfMonth = DateTime(cleanDay.year, cleanDay.month + 1, 0).day;
        final targetDay =
            cleanStart.day > lastDayOfMonth ? lastDayOfMonth : cleanStart.day;
        return cleanDay.day == targetDay;
    }
  }

  static const _dayShort = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
  static const _months = [
    'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin',
    'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.',
  ];

  static const _monthsFull = [
    'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
    'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre',
  ];

  String _formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

  void _goToday() {
    final now = DateTime.now();
    setState(() {
      _weekStart = _mondayOf(now);
      _focusedMonth = DateTime(now.year, now.month, 1);
      _selectedDay = DateTime(now.year, now.month, now.day);
    });
  }

  void _cycleViewMode() {
    setState(() {
      final values = _AgendaViewMode.values;
      _viewMode = values[(_viewMode.index + 1) % values.length];
    });
  }

  void _openScheduleSheet(BuildContext context, ShoppingList list) {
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
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          current.name,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          controller.selectList(current.id);
                          Navigator.pop(ctx);
                          widget.onOpenList();
                        },
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: const Text('Ouvrir'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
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

  void _openPickListForDay(
    BuildContext context,
    DateTime day,
    List<ShoppingList> activeLists,
  ) {
    final controller = ref.read(shoppingControllerProvider.notifier);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.82,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              Text(
                'Planifier le ${_formatDate(day)}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              if (activeLists.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('Aucune liste active à planifier.'),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: activeLists.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final l = activeLists[i];
                      final isOnDay = _isSameDay(l.scheduledDate, day);
                      return Material(
                        color: isOnDay
                            ? Theme.of(ctx)
                                .colorScheme
                                .primaryContainer
                                .withValues(alpha: 0.65)
                            : Theme.of(ctx).colorScheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(14),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          leading: Icon(
                            l.isEvent
                                ? Icons.card_giftcard_rounded
                                : (l.isRecurring
                                    ? Icons.repeat_rounded
                                    : Icons.shopping_cart_outlined),
                            color: Theme.of(ctx).colorScheme.primary,
                          ),
                          title: Text(
                            l.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: l.scheduledDate != null
                              ? Text(
                                  [
                                    'Prévue le ${_formatDate(l.scheduledDate!)}',
                                    if (l.isRecurring) l.recurrence.shortLabel,
                                  ].join(' • '),
                                  style: const TextStyle(fontSize: 12),
                                )
                              : null,
                          trailing: isOnDay
                              ? const Icon(Icons.check_circle_rounded)
                              : const Icon(Icons.add_circle_outline_rounded),
                          onTap: () {
                            controller.scheduleList(l.id, isOnDay ? null : day);
                            Navigator.pop(ctx);
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(shoppingControllerProvider);
    final controller = ref.read(shoppingControllerProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final activeLists = state.activeLists;
    final weekDays = List.generate(7, (i) => _weekStart.add(Duration(days: i)));
    final today = DateTime.now();

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Agenda'),
        actions: [
          IconButton(
            tooltip: 'Changer d’affichage',
            onPressed: _cycleViewMode,
            icon: Icon(
              _viewMode == _AgendaViewMode.week
                  ? Icons.calendar_view_month_rounded
                  : (_viewMode == _AgendaViewMode.month
                      ? Icons.view_agenda_outlined
                      : Icons.calendar_view_week_rounded),
              size: 21,
            ),
          ),
          TextButton(
            onPressed: _goToday,
            child: const Text('Aujourd’hui'),
          ),
        ],
      ),
      body: Column(
        children: [
          // Sélecteur de vue compact : Semaine / Mois / À venir
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<_AgendaViewMode>(
                showSelectedIcon: false,
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                segments: const [
                  ButtonSegment(
                    value: _AgendaViewMode.week,
                    icon: Icon(Icons.calendar_view_week_rounded, size: 16),
                    label: Text('Semaine', style: TextStyle(fontSize: 12)),
                  ),
                  ButtonSegment(
                    value: _AgendaViewMode.month,
                    icon: Icon(Icons.calendar_view_month_rounded, size: 16),
                    label: Text('Mois', style: TextStyle(fontSize: 12)),
                  ),
                  ButtonSegment(
                    value: _AgendaViewMode.upcoming,
                    icon: Icon(Icons.view_agenda_outlined, size: 16),
                    label: Text('À venir', style: TextStyle(fontSize: 12)),
                  ),
                ],
                selected: {_viewMode},
                onSelectionChanged: (sel) =>
                    setState(() => _viewMode = sel.first),
              ),
            ),
          ),

          // Barre horizontale scrollable des listes (appui long pour glisser)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Row(
              children: [
                Text(
                  'LISTES (appui long pour glisser)',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: cs.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 46,
            child: activeLists.isEmpty
                ? Center(
                    child: Text(
                      'Aucune liste active',
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(fontSize: 12),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: activeLists.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final l = activeLists[index];
                  final chipColor = l.colorHex != null
                      ? AppColors.fromHex(l.colorHex!, fallback: cs.primary)
                      : cs.primary;
                  final chip = Chip(
                        side: BorderSide(color: chipColor.withValues(alpha: 0.55)),
                        avatar: Icon(
                          l.isRecurring
                              ? Icons.repeat_rounded
                              : Icons.circle,
                          size: l.isRecurring ? 16 : 11,
                          color: chipColor,
                        ),
                        label: Text(
                          l.name,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                      return LongPressDraggable<ShoppingList>(
                        data: l,
                        hapticFeedbackOnStart: true,
                        delay: const Duration(milliseconds: 220),
                        feedback: Material(
                          color: cs.primary,
                          borderRadius: BorderRadius.circular(14),
                          elevation: 8,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: Text(
                              l.name,
                              style: TextStyle(
                                color: cs.onPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        childWhenDragging: Opacity(opacity: 0.35, child: chip),
                        child: GestureDetector(
                          onTap: () => _openScheduleSheet(context, l),
                          child: chip,
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 6),
          // Contenu dynamique selon la vue sélectionnée
          Expanded(
            child: switch (_viewMode) {
              _AgendaViewMode.week => _buildWeekView(
                  context,
                  cs,
                  controller,
                  activeLists,
                  weekDays,
                  today,
                ),
              _AgendaViewMode.month => _buildMonthView(
                  context,
                  cs,
                  controller,
                  activeLists,
                  today,
                ),
              _AgendaViewMode.upcoming => _buildUpcomingView(
                  context,
                  cs,
                  activeLists,
                  today,
                ),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildWeekView(
    BuildContext context,
    ColorScheme cs,
    ShoppingController controller,
    List<ShoppingList> activeLists,
    List<DateTime> weekDays,
    DateTime today,
  ) {
    return Column(
      children: [
          // Navigation semaine
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () => setState(
                    () => _weekStart = _weekStart.subtract(const Duration(days: 7)),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Semaine du ${_formatDate(weekDays.first)} au ${_formatDate(weekDays.last)}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: () => setState(
                    () => _weekStart = _weekStart.add(const Duration(days: 7)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                for (var i = 0; i < weekDays.length; i++)
                  Builder(
                    builder: (context) {
                      final day = weekDays[i];
                      final isToday = _isSameDay(day, today);
                      final dayLists = activeLists
                          .where((l) => _occursOnDay(l, day))
                          .toList();

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: DragTarget<ShoppingList>(
                          onAcceptWithDetails: (details) {
                            controller.scheduleList(details.data.id, day);
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  duration: const Duration(milliseconds: 1400),
                                  content: Text(
                                    '« ${details.data.name} » planifiée le ${_formatDate(day)}',
                                  ),
                                ),
                              );
                          },
                          builder: (context, candidates, rejected) {
                            final hovering = candidates.isNotEmpty;
                            return Material(
                              color: hovering
                                  ? cs.primaryContainer.withValues(alpha: 0.7)
                                  : cs.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide(
                                  color: hovering || isToday
                                      ? cs.primary
                                      : cs.outline.withValues(alpha: 0.7),
                                  width: hovering || isToday ? 1.5 : 1,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => _openPickListForDay(
                                  context,
                                  day,
                                  activeLists,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      SizedBox(
                                        width: 58,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _dayShort[i],
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: isToday
                                                    ? cs.primary
                                                    : cs.onSurface
                                                        .withValues(alpha: 0.6),
                                              ),
                                            ),
                                            Text(
                                              '${day.day}',
                                              style: TextStyle(
                                                fontSize: 20,
                                                fontWeight: FontWeight.w900,
                                                color: isToday
                                                    ? cs.primary
                                                    : cs.onSurface,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: dayLists.isEmpty
                                            ? Text(
                                                hovering
                                                    ? 'Déposer ici'
                                                    : 'Touchez pour ajouter une liste',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: cs.onSurface.withValues(
                                                    alpha: hovering ? 0.9 : 0.42,
                                                  ),
                                                ),
                                              )
                                            : Wrap(
                                                spacing: 6,
                                                runSpacing: 6,
                                                children: dayLists.map((l) {
                                                  final isProjected = !_isSameDay(
                                                    l.scheduledDate,
                                                    day,
                                                  );
                                                  final pill = ActionChip(
                                                    backgroundColor: isProjected
                                                        ? cs.primaryContainer
                                                            .withValues(alpha: 0.45)
                                                        : null,
                                                    avatar: Icon(
                                                      l.isRecurring
                                                          ? Icons.repeat_rounded
                                                          : Icons
                                                              .shopping_cart_rounded,
                                                      size: 14,
                                                      color: cs.primary,
                                                    ),
                                                    label: Text(
                                                      isProjected
                                                          ? '${l.name} (réc.)'
                                                          : (l.isRecurring
                                                              ? '${l.name} • ${l.recurrence.shortLabel}'
                                                              : l.name),
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                    ),
                                                    onPressed: () =>
                                                        _openScheduleSheet(
                                                            context, l),
                                                  );
                                                  if (isProjected) return pill;
                                                  return LongPressDraggable<
                                                      ShoppingList>(
                                                    data: l,
                                                    hapticFeedbackOnStart: true,
                                                    delay: const Duration(
                                                      milliseconds: 280,
                                                    ),
                                                    feedback: Material(
                                                      color: cs.primary,
                                                      borderRadius:
                                                          BorderRadius.circular(12),
                                                      elevation: 6,
                                                      child: Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 12,
                                                          vertical: 8,
                                                        ),
                                                        child: Text(
                                                          l.name,
                                                          style: TextStyle(
                                                            color: cs.onPrimary,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    childWhenDragging: Opacity(
                                                      opacity: 0.35,
                                                      child: pill,
                                                    ),
                                                    child: pill,
                                                  );
                                                }).toList(),
                                              ),
                                      ),
                                      Icon(
                                        Icons.add_rounded,
                                        size: 18,
                                        color:
                                            cs.onSurface.withValues(alpha: 0.35),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildMonthView(
    BuildContext context,
    ColorScheme cs,
    ShoppingController controller,
    List<ShoppingList> activeLists,
    DateTime today,
  ) {
    final firstOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final leadingEmpty = firstOfMonth.weekday - 1; // Lun = 0
    final totalCells = ((leadingEmpty + daysInMonth + 6) ~/ 7) * 7;

    final selectedLists =
        activeLists.where((l) => _occursOnDay(l, _selectedDay)).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
      children: [
        // Navigation mois
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left_rounded),
              onPressed: () => setState(
                () => _focusedMonth =
                    DateTime(_focusedMonth.year, _focusedMonth.month - 1, 1),
              ),
            ),
            Expanded(
              child: Text(
                '${_monthsFull[_focusedMonth.month - 1]} ${_focusedMonth.year}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right_rounded),
              onPressed: () => setState(
                () => _focusedMonth =
                    DateTime(_focusedMonth.year, _focusedMonth.month + 1, 1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        // En-tête Lun..Dim
        Row(
          children: _dayShort
              .map(
                (d) => Expanded(
                  child: Center(
                    child: Text(
                      d,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 6),
        // Grille du mois (chaque jour est un DragTarget !)
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 0.92,
          ),
          itemCount: totalCells,
          itemBuilder: (context, index) {
            final dayNum = index - leadingEmpty + 1;
            if (dayNum < 1 || dayNum > daysInMonth) {
              return const SizedBox.shrink();
            }
            final day = DateTime(_focusedMonth.year, _focusedMonth.month, dayNum);
            final isToday = _isSameDay(day, today);
            final isSelected = _isSameDay(day, _selectedDay);
            final dayLists =
                activeLists.where((l) => _occursOnDay(l, day)).toList();

            return DragTarget<ShoppingList>(
              onAcceptWithDetails: (details) {
                controller.scheduleList(details.data.id, day);
                setState(() => _selectedDay = day);
              },
              builder: (context, candidates, _) {
                final hovering = candidates.isNotEmpty;
                return Material(
                  color: hovering || isSelected
                      ? cs.primaryContainer.withValues(alpha: hovering ? 0.85 : 0.6)
                      : cs.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: hovering || isSelected || isToday
                          ? cs.primary
                          : cs.outline.withValues(alpha: 0.55),
                      width: hovering || isSelected || isToday ? 1.5 : 0.8,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => setState(() => _selectedDay = day),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$dayNum',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isToday || isSelected
                                ? FontWeight.w900
                                : FontWeight.w600,
                            color: isToday || isSelected
                                ? cs.primary
                                : cs.onSurface,
                          ),
                        ),
                        const SizedBox(height: 3),
                        if (dayLists.isNotEmpty)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (final dl in dayLists.take(3))
                                Container(
                                  width: 5,
                                  height: 5,
                                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                                  decoration: BoxDecoration(
                                    color: dl.colorHex != null
                                        ? AppColors.fromHex(dl.colorHex!, fallback: cs.primary)
                                        : cs.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          )
                        else
                          const SizedBox(height: 5),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
        const SizedBox(height: 16),
        // Détail du jour sélectionné
        Row(
          children: [
            Expanded(
              child: Text(
                'Prévu le ${_formatDate(_selectedDay)}',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () =>
                  _openPickListForDay(context, _selectedDay, activeLists),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Ajouter'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (selectedLists.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: cs.outline.withValues(alpha: 0.6)),
            ),
            child: Text(
              'Aucune liste ce jour. Touchez « Ajouter » ou glissez une liste sur la case.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12.5),
            ),
          )
        else
          for (final l in selectedLists)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: cs.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: cs.outline.withValues(alpha: 0.7)),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: Icon(
                    l.isEvent
                        ? Icons.card_giftcard_rounded
                        : (l.isRecurring
                            ? Icons.repeat_rounded
                            : Icons.shopping_cart_rounded),
                    color: cs.primary,
                  ),
                  title: Text(
                    l.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    l.isRecurring ? l.recurrence.shortLabel : 'Date unique',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _openScheduleSheet(context, l),
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildUpcomingView(
    BuildContext context,
    ColorScheme cs,
    List<ShoppingList> activeLists,
    DateTime today,
  ) {
    final cleanToday = DateTime(today.year, today.month, today.day);
    final entries = <(DateTime, ShoppingList, bool)>[];

    for (var offset = 0; offset < 30; offset++) {
      final day = cleanToday.add(Duration(days: offset));
      for (final l in activeLists) {
        if (_occursOnDay(l, day)) {
          entries.add((day, l, !_isSameDay(l.scheduledDate, day)));
        }
      }
    }

    if (entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            'Aucune course planifiée dans les 30 prochains jours.\nTouchez une liste en haut ou passez en vue Semaine / Mois.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final (day, list, isProjected) = entries[index];
        final isToday = _isSameDay(day, cleanToday);
        final dayLabel = _dayShort[(day.weekday - 1).clamp(0, 6)];

        return Material(
          color: cs.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: isToday
                  ? cs.primary
                  : cs.outline.withValues(alpha: 0.7),
              width: isToday ? 1.5 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _openScheduleSheet(context, list),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: isToday
                          ? cs.primaryContainer
                          : cs.surfaceContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Text(
                          isToday ? 'Auj.' : dayLabel,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: isToday
                                ? cs.primary
                                : cs.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                        Text(
                          '${day.day} ${_months[day.month - 1]}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: isToday ? cs.primary : cs.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          list.name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isProjected
                              ? 'Récurrence • ${list.recurrence.shortLabel}'
                              : (list.isRecurring
                                  ? 'Planifiée • ${list.recurrence.shortLabel}'
                                  : 'Date unique'),
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    list.isEvent
                        ? Icons.card_giftcard_rounded
                        : (list.isRecurring
                            ? Icons.repeat_rounded
                            : Icons.shopping_cart_outlined),
                    size: 18,
                    color: cs.primary,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
