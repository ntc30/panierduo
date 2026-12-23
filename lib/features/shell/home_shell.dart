import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../agenda/screens/agenda_screen.dart';
import '../catalog/screens/catalog_screen.dart';
import '../household/screens/household_screen.dart';
import '../lists/screens/lists_screen.dart';
import '../shopping/screens/shopping_list_screen.dart';
import '../shopping/state/shopping_controller.dart';
import 'install_prompt_sheet.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell>
    with WidgetsBindingObserver {
  int _currentIndex = 0;
  bool _checkedInstallPrompt = false;
  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowInstallPrompt());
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
    _syncTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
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

    final pages = [
      const ShoppingListScreen(),
      ListsScreen(onListSelected: () => setState(() => _currentIndex = 0)),
      AgendaScreen(onOpenList: () => setState(() => _currentIndex = 0)),
      const CatalogScreen(),
      const HouseholdScreen(),
    ];

    return Scaffold(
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
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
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
              isLabelVisible: pendingJoinCount > 0,
              label: Text('$pendingJoinCount', style: const TextStyle(fontSize: 10)),
              child: const Icon(Icons.person_outline_rounded),
            ),
            selectedIcon: Badge(
              isLabelVisible: pendingJoinCount > 0,
              label: Text('$pendingJoinCount', style: const TextStyle(fontSize: 10)),
              child: const Icon(Icons.person_rounded),
            ),
            label: 'Mon compte',
          ),
        ],
      ),
    );
  }
}
