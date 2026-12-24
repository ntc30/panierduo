import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/invite_link_service.dart';
import '../../core/platform/push_notification_service.dart';
import '../../core/theme/app_colors.dart';
import '../agenda/screens/agenda_screen.dart';
import '../ai/screens/ai_screen.dart';
import '../catalog/screens/catalog_screen.dart';
import '../household/screens/household_screen.dart';
import '../lists/screens/lists_screen.dart';
import '../shopping/screens/shopping_list_screen.dart';
import '../shopping/state/shopping_controller.dart';
import '../shopping/widgets/notifications_sheet.dart';
import 'install_prompt_sheet.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell>
    with WidgetsBindingObserver {
  int _currentIndex = 0;
  final List<int> _tabHistory = [];
  bool _checkedInstallPrompt = false;
  bool _checkedPendingInvite = false;
  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PushNotificationService.setOnOpenCallback(_handleNotificationOpen);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _maybeOpenListFromUrl();
      await _maybeShowPendingInvite();
      await _maybeShowInstallPrompt();
    });
    // Filet de sécurité : resynchronise toutes les 25s tant que l'app est ouverte
    // (utile si un réseau mobile met la WebSocket Realtime en veille).
    _syncTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      if (!mounted) return;
      final s = ref.read(shoppingControllerProvider);
      if (s.isCloudSynced) {
        unawaited(ref.read(shoppingControllerProvider.notifier).refreshFromCloud());
      }
    });
  }

  @override
  void dispose() {
    PushNotificationService.setOnOpenCallback(null);
    _syncTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _maybeOpenListFromUrl() async {
    final listId = Uri.base.queryParameters['list_id']?.trim();
    if (listId == null || listId.isEmpty) return;
    await _handleNotificationOpen(listId: listId);
  }

  Future<void> _handleNotificationOpen({
    String? listId,
    String? title,
    String? body,
  }) async {
    if (!mounted) return;
    final controller = ref.read(shoppingControllerProvider.notifier);
    final cleanListId = listId?.trim();
    if (ref.read(shoppingControllerProvider).isCloudSynced ||
        (cleanListId != null && cleanListId.isNotEmpty)) {
      await controller.refreshFromCloud();
    }
    if (!mounted) return;

    if (cleanListId != null && cleanListId.isNotEmpty) {
      final exists = ref
          .read(shoppingControllerProvider)
          .snapshot
          .lists
          .any((l) => l.id == cleanListId);
      if (exists) {
        controller.selectList(cleanListId);
        _selectTab(0);
        return;
      }
    }

    final text = '${title ?? ''} ${body ?? ''}'.toLowerCase();
    if (text.contains('ia') ||
        text.contains('recette') ||
        text.contains('ticket') ||
        text.contains('demande') ||
        text.contains('icône') ||
        text.contains('icone')) {
      _selectTab(4);
      return;
    }

    _selectTab(0);
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => const NotificationsSheet(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final s = ref.read(shoppingControllerProvider);
      if (s.isCloudSynced) {
        unawaited(ref.read(shoppingControllerProvider.notifier).refreshFromCloud());
      }
    }
  }

  void _selectTab(int nextIndex) {
    if (nextIndex == _currentIndex) return;
    setState(() {
      _tabHistory.add(_currentIndex);
      if (_tabHistory.length > 20) _tabHistory.removeAt(0);
      _currentIndex = nextIndex;
    });
  }

  void _handleBack() {
    if (_tabHistory.isNotEmpty) {
      setState(() => _currentIndex = _tabHistory.removeLast());
    } else if (_currentIndex != 0) {
      setState(() => _currentIndex = 0);
    }
  }

  Future<void> _maybeShowPendingInvite() async {
    if (_checkedPendingInvite) return;
    _checkedPendingInvite = true;
    final code = await InviteLinkService.readPending();
    if (code == null || !mounted) return;

    final codeCtrl = TextEditingController(text: code);
    String? error;
    bool sending = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('Invitation au foyer'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Le code d’invitation a été pré-rempli. Envoyez la demande pour rejoindre ce foyer (le propriétaire devra accepter).',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: codeCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Code d’invitation',
                  prefixIcon: Icon(Icons.vpn_key_outlined),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: sending
                  ? null
                  : () async {
                      await InviteLinkService.clear();
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
              child: const Text('Ignorer'),
            ),
            FilledButton.icon(
              onPressed: sending
                  ? null
                  : () async {
                      setStateDialog(() {
                        sending = true;
                        error = null;
                      });
                      final err = await ref
                          .read(shoppingControllerProvider.notifier)
                          .requestJoinByCode(codeCtrl.text);
                      if (!ctx.mounted) return;
                      if (err != null) {
                        setStateDialog(() {
                          sending = false;
                          error = err;
                        });
                        return;
                      }
                      await InviteLinkService.clear();
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: AppColors.primary,
                            content: Text(
                              'Demande envoyée ! En attente de validation du propriétaire.',
                            ),
                          ),
                        );
                      }
                    },
              icon: const Icon(Icons.send_rounded, size: 17),
              label: Text(sending ? 'Envoi…' : 'Envoyer'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _maybeShowInstallPrompt() async {
    if (_checkedInstallPrompt) return;
    _checkedInstallPrompt = true;
    final shouldShow = await InstallPromptSheet.shouldAutoShow();
    if (!shouldShow || !mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => const InstallPromptSheet(isFirstLaunch: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(
      shoppingControllerProvider.select((s) => s.lastSyncEvent),
      (prev, next) {
        if (next != null && next.isNotEmpty && mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(next),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(milliseconds: 2200),
              ),
            );
          ref.read(shoppingControllerProvider.notifier).clearSyncEvent();
        }
      },
    );

    final pendingJoinCount = ref.watch(
      shoppingControllerProvider
          .select((s) => s.snapshot.pendingJoinRequests.length),
    );
    final isAiAdmin = ref.watch(
      shoppingControllerProvider.select((s) => s.isAiAdmin),
    );
    final pendingAiCount = ref.watch(
      shoppingControllerProvider.select((s) => s.pendingAiRequestsCount),
    );
    final aiBadgeCount = isAiAdmin ? pendingAiCount : 0;

    final pages = [
      const ShoppingListScreen(),
      ListsScreen(onListSelected: () => _selectTab(0)),
      AgendaScreen(onOpenList: () => _selectTab(0)),
      const CatalogScreen(),
      AiScreen(onOpenShoppingList: () => _selectTab(0)),
      const HouseholdScreen(),
    ];

    final canPopApp = _tabHistory.isEmpty && _currentIndex == 0;

    return PopScope(
      canPop: canPopApp,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: IndexedStack(
              index: _currentIndex,
              children: pages,
            ),
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: _selectTab,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.shopping_cart_outlined),
              selectedIcon: Icon(Icons.shopping_cart_rounded),
              label: 'Courses',
            ),
            const NavigationDestination(
              icon: Icon(Icons.list_alt_outlined),
              selectedIcon: Icon(Icons.list_alt_rounded),
              label: 'Listes',
            ),
            const NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month_rounded),
              label: 'Agenda',
            ),
            const NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2_rounded),
              label: 'Articles',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: aiBadgeCount > 0,
                label: Text('$aiBadgeCount', style: const TextStyle(fontSize: 10)),
                child: const _PremiumAiNavIcon(selected: false),
              ),
              selectedIcon: Badge(
                isLabelVisible: aiBadgeCount > 0,
                label: Text('$aiBadgeCount', style: const TextStyle(fontSize: 10)),
                child: const _PremiumAiNavIcon(selected: true),
              ),
              label: 'IA',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: pendingJoinCount > 0,
                label: Text('$pendingJoinCount', style: const TextStyle(fontSize: 10)),
                child: const Icon(Icons.person_outline_rounded),
              ),
              selectedIcon: Badge(
                isLabelVisible: pendingJoinCount > 0,
                label: Text('$pendingJoinCount', style: const TextStyle(fontSize: 10)),
                child: const Icon(Icons.person_rounded),
              ),
              label: 'Compte',
            ),
          ],
        ),
      ),
    );
  }
}

class _PremiumAiNavIcon extends StatelessWidget {
  const _PremiumAiNavIcon({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: selected
              ? const [Color(0xFF7C3AED), Color(0xFFD97706)]
              : const [Color(0xCC7C3AED), Color(0xCC4F46E5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(9),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.35),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: const Icon(
        Icons.auto_awesome_rounded,
        size: 16,
        color: Colors.white,
      ),
    );
  }
}
