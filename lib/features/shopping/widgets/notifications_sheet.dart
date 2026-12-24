import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/push_notification_service.dart';
import '../../../core/platform/system_notifications.dart';
import '../../../core/theme/app_colors.dart';
import '../state/shopping_controller.dart';

class NotificationsSheet extends ConsumerStatefulWidget {
  const NotificationsSheet({super.key});

  @override
  ConsumerState<NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends ConsumerState<NotificationsSheet> {
  NotificationPermissionStatus _perm = SystemNotifications.permission;
  bool _requesting = false;

  @override
  void initState() {
    super.initState();
    _loadPermission();
  }

  Future<void> _loadPermission() async {
    final status = await PushNotificationService.getPermissionStatus();
    if (mounted) setState(() => _perm = status);
  }

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'À l’instant';
    if (diff.inMinutes < 60) return 'Il y a ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'Il y a ${diff.inHours} h';
    return 'Il y a ${diff.inDays} j';
  }

  (IconData, Color) _iconForType(String type, ColorScheme cs) {
    switch (type) {
      case 'approval_needed':
        return (Icons.hourglass_top_rounded, AppColors.warning);
      case 'item_approved':
        return (Icons.check_circle_rounded, AppColors.primary);
      case 'item_rejected':
        return (Icons.cancel_rounded, AppColors.danger);
      case 'list_completed':
        return (Icons.celebration_rounded, cs.secondary);
      case 'join_request':
        return (Icons.person_add_alt_1_rounded, AppColors.warning);
      case 'join_approved':
        return (Icons.group_add_rounded, AppColors.primary);
      case 'ai_request_created':
        return (Icons.auto_awesome_rounded, const Color(0xFF7C3AED));
      case 'ai_request_completed':
        return (Icons.auto_awesome_rounded, AppColors.primary);
      case 'ai_request_rejected':
        return (Icons.cancel_rounded, AppColors.danger);
      default:
        return (Icons.add_shopping_cart_rounded, cs.primary);
    }
  }

  Future<void> _enableSystemAlerts() async {
    setState(() => _requesting = true);
    final next = await ref
        .read(shoppingControllerProvider.notifier)
        .enablePushNotifications();
    if (!mounted) return;
    setState(() {
      _perm = next;
      _requesting = false;
    });
    if (next == NotificationPermissionStatus.granted) {
      await SystemNotifications.show(
        title: 'Alertes activées',
        body: 'Vous serez prévenu dès qu’un membre ajoute ou valide un article.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(shoppingControllerProvider);
    final controller = ref.read(shoppingControllerProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final notifs = state.sortedNotifications;
    final uid = state.snapshot.currentUserId;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Notifications',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                if (state.unreadNotificationsCount > 0)
                  TextButton(
                    onPressed: controller.markAllNotificationsRead,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Tout lire'),
                  ),
                if (notifs.isNotEmpty)
                  TextButton.icon(
                    onPressed: controller.clearAllNotifications,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.delete_sweep_rounded, size: 18),
                    label: const Text('Tout effacer'),
                  ),
                IconButton(
                  tooltip: 'Baisser / Fermer',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 26),
                ),
              ],
            ),
            if ((kIsWeb && _perm != NotificationPermissionStatus.unsupported) ||
                (!kIsWeb && PushNotificationService.isSupportedOnPlatform)) ...[
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: _perm == NotificationPermissionStatus.granted
                      ? cs.primaryContainer.withValues(alpha: 0.45)
                      : cs.surfaceContainer,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _perm == NotificationPermissionStatus.granted
                        ? cs.primary.withValues(alpha: 0.4)
                        : cs.outline.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _perm == NotificationPermissionStatus.granted
                          ? Icons.notifications_active_rounded
                          : (_perm == NotificationPermissionStatus.denied
                              ? Icons.notifications_off_outlined
                              : Icons.notifications_outlined),
                      size: 18,
                      color: _perm == NotificationPermissionStatus.granted
                          ? cs.primary
                          : cs.onSurface.withValues(alpha: 0.7),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _perm == NotificationPermissionStatus.granted
                            ? 'Alertes activées sur ce téléphone'
                            : (_perm == NotificationPermissionStatus.denied
                                ? 'Alertes bloquées dans les réglages du navigateur'
                                : 'Recevoir aussi les alertes sur ce téléphone'),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    if (_perm == NotificationPermissionStatus.prompt)
                      FilledButton.tonal(
                        onPressed: _requesting ? null : _enableSystemAlerts,
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        child: Text(
                          _requesting ? '…' : 'Activer',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (notifs.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Text(
                    'Aucune notification pour le moment.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: notifs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final n = notifs[index];
                    final unread = !n.isReadBy(uid);
                    final (icon, color) = _iconForType(n.type, cs);

                    return Dismissible(
                      key: ValueKey('notif_${n.id}'),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 16),
                        decoration: BoxDecoration(
                          color: AppColors.danger.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.delete_outline_rounded,
                          color: AppColors.danger,
                        ),
                      ),
                      onDismissed: (_) => controller.deleteNotification(n.id),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                        decoration: BoxDecoration(
                          color: unread
                              ? color.withValues(alpha: 0.12)
                              : cs.surfaceContainer,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: unread
                                ? color.withValues(alpha: 0.45)
                                : cs.outline.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(icon, size: 18, color: color),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    n.title,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: unread
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    [
                                      if (n.body != null && n.body!.isNotEmpty)
                                        n.body!,
                                      _relativeTime(n.createdAt),
                                    ].join(' • '),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color:
                                          cs.onSurface.withValues(alpha: 0.6),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (unread)
                              Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.only(right: 2),
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            IconButton(
                              tooltip: 'Supprimer',
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: cs.onSurface.withValues(alpha: 0.55),
                              ),
                              onPressed: () =>
                                  controller.deleteNotification(n.id),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
        ),
      ),
    );
  }
}
