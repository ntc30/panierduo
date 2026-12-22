import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../state/shopping_controller.dart';

class NotificationsSheet extends ConsumerWidget {
  const NotificationsSheet({super.key});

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
      default:
        return (Icons.add_shopping_cart_rounded, cs.primary);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(shoppingControllerProvider);
    final controller = ref.read(shoppingControllerProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final notifs = state.sortedNotifications;
    final uid = state.snapshot.currentUserId;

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
                  'Notifications',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (state.unreadNotificationsCount > 0)
                TextButton(
                  onPressed: controller.markAllNotificationsRead,
                  child: const Text('Tout lire'),
                ),
            ],
          ),
          const SizedBox(height: 8),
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
              constraints: const BoxConstraints(maxHeight: 380),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: notifs.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, index) {
                  final n = notifs[index];
                  final unread = !n.isReadBy(uid);
                  final (icon, color) = _iconForType(n.type, cs);

                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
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
                                  fontWeight:
                                      unread ? FontWeight.w700 : FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                [
                                  if (n.body != null && n.body!.isNotEmpty) n.body!,
                                  _relativeTime(n.createdAt),
                                ].join(' • '),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: cs.onSurface.withValues(alpha: 0.6),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (unread)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
