import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_units.dart';
import '../../../core/constants/feature_flags.dart';
import '../../../core/platform/haptics.dart';
import '../../../core/platform/system_notifications.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/category.dart';
import '../../../data/models/household.dart';
import '../../../data/models/household_notification.dart';
import '../../../data/models/product.dart';
import '../../../data/models/shopping_list.dart';
import '../../../data/models/shopping_list_item.dart';
import '../../../data/repositories/local_shopping_repository.dart';
import '../../../data/repositories/shopping_repository.dart';
import '../../../data/repositories/supabase_shopping_repository.dart';
import '../../../data/seed/common_articles.dart';
import '../../../data/seed/initial_seed.dart';
import '../../auth/state/auth_controller.dart';

enum ShoppingViewMode { preparation, inStore }

final shoppingRepositoryProvider = Provider<ShoppingRepository>((ref) {
  if (SupabaseConfig.isInitialized) {
    // Cache isolé pour le mode cloud : ne mélange jamais avec les données démo !
    return LocalShoppingRepository(
      storageKey: 'panierduo_cloud_cache_v1',
      seedWhenEmpty: false,
    );
  }
  return LocalShoppingRepository();
});

class ShoppingState {
  const ShoppingState({
    required this.snapshot,
    required this.mode,
    required this.isLoading,
    this.isCloudSynced = false,
    this.lastSyncEvent,
  });

  final AppSnapshot snapshot;
  final ShoppingViewMode mode;
  final bool isLoading;
  final bool isCloudSynced;
  final String? lastSyncEvent;

  AppUser get currentUser {
    if (snapshot.users.isEmpty) {
      return AppUser(
        id: snapshot.currentUserId,
        displayName: 'Moi',
        colorHex: '#10B981',
        subscriptionTier: PlanTier.free,
        createdAt: DateTime.fromMillisecondsSinceEpoch(0),
      );
    }
    return snapshot.users.firstWhere(
      (u) => u.id == snapshot.currentUserId,
      orElse: () => snapshot.users.first,
    );
  }

  AppUser userById(String userId) {
    if (snapshot.users.isEmpty) return currentUser;
    return snapshot.users.firstWhere(
      (u) => u.id == userId,
      orElse: () => currentUser,
    );
  }

  ShoppingList? get activeList {
    if (snapshot.lists.isEmpty) return null;
    return snapshot.lists.firstWhere(
      (l) => l.id == snapshot.activeListId,
      orElse: () => snapshot.lists.first,
    );
  }

  List<ShoppingList> get activeLists =>
      snapshot.lists.where((l) => !l.isArchived).toList();

  List<ShoppingList> get archivedLists =>
      snapshot.lists.where((l) => l.isArchived).toList();

  List<ShoppingCategory> get sortedCategories {
    final copy = [...snapshot.categories];
    copy.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return copy;
  }

  ShoppingCategory categoryById(String id) {
    if (snapshot.categories.isEmpty) {
      return const ShoppingCategory(
        id: 'cat_fallback',
        name: 'Autre',
        iconName: 'category',
        colorHex: '#64748B',
        sortOrder: 99,
      );
    }
    return snapshot.categories.firstWhere(
      (c) => c.id == id,
      orElse: () => snapshot.categories.first,
    );
  }

  List<ShoppingListItem> itemsForList(String listId) {
    final listItems = snapshot.items.where((i) => i.listId == listId).toList();
    listItems.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return listItems;
  }

  List<ShoppingListItem> get activeListItems {
    final list = activeList;
    if (list == null) return const [];
    return itemsForList(list.id);
  }

  HouseholdRole roleForUser(String userId) {
    for (final m in snapshot.members) {
      if (m.userId == userId) return m.role;
    }
    return HouseholdRole.member;
  }

  HouseholdRole get currentUserRole => roleForUser(snapshot.currentUserId);
  bool get isCurrentUserChild => currentUserRole.isChild;
  bool get canCurrentUserApprove => currentUserRole.canApproveItems;

  List<ShoppingListItem> get pendingApprovalItems =>
      activeListItems.where((i) => i.isPending).toList();

  List<ShoppingListItem> get uncheckedItems =>
      activeListItems.where((i) => !i.isChecked && i.isApproved).toList();

  List<ShoppingListItem> get checkedItems {
    final checked = activeListItems
        .where((i) => i.isChecked && i.isApproved)
        .toList();
    checked.sort((a, b) => (b.checkedAt ?? b.createdAt).compareTo(a.checkedAt ?? a.createdAt));
    return checked;
  }

  List<HouseholdNotification> get sortedNotifications {
    final copy = [...snapshot.notifications];
    copy.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return copy;
  }

  int get unreadNotificationsCount => snapshot.notifications
      .where((n) => !n.isReadBy(snapshot.currentUserId))
      .length;

  double get activeProgress {
    final approved = activeListItems.where((i) => i.isApproved).length;
    if (approved == 0) return 0;
    return checkedItems.length / approved;
  }

  double? get activeListEstimatedTotal {
    var sum = 0.0;
    var hasAnyPrice = false;
    for (final item in activeListItems) {
      final t = AppUnits.lineTotal(item.quantity, item.unit, item.unitPrice);
      if (t != null) {
        sum += t;
        hasAnyPrice = true;
      }
    }
    return hasAnyPrice ? sum : null;
  }

  double? get activeListCheckedTotal {
    var sum = 0.0;
    var hasAnyPrice = false;
    for (final item in checkedItems) {
      final t = AppUnits.lineTotal(item.quantity, item.unit, item.unitPrice);
      if (t != null) {
        sum += t;
        hasAnyPrice = true;
      }
    }
    return hasAnyPrice ? sum : null;
  }

  int get activeListPricedCount {
    return activeListItems
        .where((i) => i.unitPrice != null && i.unitPrice! > 0)
        .length;
  }

  List<Product> get favoriteProducts {
    final favs = snapshot.products.where((p) => p.isFavorite).toList();
    favs.sort((a, b) => b.purchaseCount.compareTo(a.purchaseCount));
    return favs;
  }

  List<Product> get mostPurchasedProducts {
    final sorted = [...snapshot.products];
    sorted.sort((a, b) {
      final countDiff = b.purchaseCount.compareTo(a.purchaseCount);
      if (countDiff != 0) return countDiff;
      final aDate = a.lastPurchasedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = b.lastPurchasedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bDate.compareTo(aDate);
    });
    return sorted;
  }

  Product? productById(String? id) {
    if (id == null) return null;
    for (final p in snapshot.products) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Magasins distincts déjà renseignés sur les articles ou les lignes de liste.
  List<String> get knownStores {
    final map = <String, String>{};
    for (final p in snapshot.products) {
      final s = p.defaultStore?.trim();
      if (s != null && s.isNotEmpty) map.putIfAbsent(s.toLowerCase(), () => s);
    }
    for (final i in snapshot.items) {
      final s = i.store?.trim();
      if (s != null && s.isNotEmpty) map.putIfAbsent(s.toLowerCase(), () => s);
    }
    final list = map.values.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  ShoppingState copyWith({
    AppSnapshot? snapshot,
    ShoppingViewMode? mode,
    bool? isLoading,
    bool? isCloudSynced,
    String? lastSyncEvent,
    bool clearSyncEvent = false,
  }) {
    return ShoppingState(
      snapshot: snapshot ?? this.snapshot,
      mode: mode ?? this.mode,
      isLoading: isLoading ?? this.isLoading,
      isCloudSynced: isCloudSynced ?? this.isCloudSynced,
      lastSyncEvent: clearSyncEvent ? null : (lastSyncEvent ?? this.lastSyncEvent),
    );
  }
}

final shoppingControllerProvider =
    NotifierProvider<ShoppingController, ShoppingState>(ShoppingController.new);

class ShoppingController extends Notifier<ShoppingState> {
  static const _uuid = Uuid();
  late ShoppingRepository _repo;
  SupabaseSyncService? _cloud;
  bool _initialized = false;
  Timer? _realtimeDebounce;
  bool _hasLoadedCloudOnce = false;
  bool _isRefreshing = false;

  String _newId(String prefix) =>
      _cloud != null ? _uuid.v4() : '${prefix}_${_uuid.v4().substring(0, 8)}';

  static const _listsOrderPrefsKey = 'smartpanier_lists_order_v1';
  List<String> _savedListOrder = const [];

  Future<void> _loadSavedListOrder() async {
    final prefs = await SharedPreferences.getInstance();
    _savedListOrder = prefs.getStringList(_listsOrderPrefsKey) ?? const [];
  }

  List<ShoppingList> _applySavedListOrder(List<ShoppingList> raw) {
    if (_savedListOrder.isEmpty) return raw;
    final rank = <String, int>{
      for (var i = 0; i < _savedListOrder.length; i++) _savedListOrder[i]: i,
    };
    final sorted = [...raw];
    sorted.sort((a, b) {
      final ra = rank[a.id] ?? 9999;
      final rb = rank[b.id] ?? 9999;
      return ra.compareTo(rb);
    });
    return sorted;
  }

  /// Réorganise l'ordre d'affichage des listes actives (drag & drop haut/bas).
  void reorderActiveLists(int oldIndex, int newIndex) {
    final actives = [...state.activeLists];
    if (oldIndex < 0 ||
        oldIndex >= actives.length ||
        newIndex < 0 ||
        newIndex >= actives.length) {
      return;
    }
    final moved = actives.removeAt(oldIndex);
    actives.insert(newIndex, moved);
    final archived = state.archivedLists;
    final reorderedAll = [...actives, ...archived];
    _savedListOrder = reorderedAll.map((l) => l.id).toList();
    unawaited(AppHaptics.light());
    _commit(state.snapshot.copyWith(lists: reorderedAll));
    unawaited(
      SharedPreferences.getInstance().then(
        (prefs) => prefs.setStringList(_listsOrderPrefsKey, _savedListOrder),
      ),
    );
  }

  @override
  ShoppingState build() {
    _repo = ref.watch(shoppingRepositoryProvider);
    final client = SupabaseConfig.clientOrNull;
    if (client != null) {
      _cloud = SupabaseSyncService(client);
    }

    // Recharge automatiquement depuis le cloud quand la session Supabase change
    ref.listen<String?>(
      authControllerProvider.select((a) => a.sessionUserId),
      (prev, next) {
        if (next != null && next != prev && _cloud != null) {
          unawaited(refreshFromCloud());
        } else if (next == null && _cloud != null) {
          _cloud!.unsubscribe();
          unawaited(_repo.resetDemoData());
          state = ShoppingState(
            snapshot: AppSnapshot.empty(isDarkMode: state.snapshot.isDarkMode),
            mode: ShoppingViewMode.preparation,
            isLoading: false,
            isCloudSynced: true,
          );
        }
      },
    );

    ref.onDispose(() {
      _realtimeDebounce?.cancel();
      _cloud?.unsubscribe();
    });

    if (!_initialized) {
      _initialized = true;
      Future.microtask(_loadInitial);
    }
    return ShoppingState(
      snapshot: _cloud != null ? AppSnapshot.empty() : InitialSeed.create(),
      mode: ShoppingViewMode.preparation,
      isLoading: true,
      isCloudSynced: _cloud != null,
    );
  }

  Future<void> _loadInitial() async {
    await _loadSavedListOrder();
    final loaded = await _repo.loadSnapshot();
    if (_cloud != null) {
      // En mode Supabase, ne jamais afficher de cache si personne n'est connecté
      // ou si le cache appartient à un autre utilisateur.
      final authUid = _cloud!.currentAuthUser?.id;
      if (authUid == null || loaded.currentUserId != authUid) {
        state = state.copyWith(
          snapshot: AppSnapshot.empty(isDarkMode: loaded.isDarkMode),
          isLoading: false,
          isCloudSynced: true,
        );
      } else {
        state = state.copyWith(snapshot: loaded, isLoading: false, isCloudSynced: true);
      }
      if (authUid != null) {
        await refreshFromCloud();
      }
      return;
    }
    state = state.copyWith(snapshot: loaded, isLoading: false);
  }

  /// Charge le snapshot complet depuis Supabase et active l'abonnement Realtime.
  Future<void> refreshFromCloud({bool showToast = false}) async {
    final cloud = _cloud;
    if (cloud == null || cloud.currentAuthUser == null) return;
    if (_isRefreshing && !showToast) return;
    _isRefreshing = true;
    try {
      final remote = await cloud.loadSnapshot(
        isDarkMode: state.snapshot.isDarkMode,
        preferredActiveListId: state.snapshot.activeListId,
      );
      if (remote == null) return;

      // Notifie le téléphone uniquement pour les nouvelles notifications d'autres membres.
      if (_hasLoadedCloudOnce) {
        final prevIds = state.snapshot.notifications.map((n) => n.id).toSet();
        for (final n in remote.notifications) {
          if (!prevIds.contains(n.id) &&
              n.actorUserId != remote.currentUserId) {
            unawaited(SystemNotifications.show(title: n.title, body: n.body));
          }
        }
      }
      _hasLoadedCloudOnce = true;

      state = state.copyWith(
        snapshot: remote,
        isLoading: false,
        isCloudSynced: true,
        lastSyncEvent: showToast ? 'Synchronisé avec le foyer' : state.lastSyncEvent,
      );
      unawaited(_repo.saveSnapshot(remote));
      cloud.subscribeToChanges(remote.household.id, (_, _) {
        _realtimeDebounce?.cancel();
        _realtimeDebounce = Timer(const Duration(milliseconds: 220), () {
          unawaited(refreshFromCloud());
        });
      });
    } catch (_) {
      // Hors-ligne (supermarché) : on conserve le cache local sans erreur bloquante.
    } finally {
      _isRefreshing = false;
    }
  }

  void _commit(AppSnapshot next, {String? syncEvent}) {
    final orderedLists = _applySavedListOrder(next.lists);
    final orderedNext = next.copyWith(lists: orderedLists);
    state = state.copyWith(
      snapshot: orderedNext,
      lastSyncEvent: syncEvent,
      clearSyncEvent: syncEvent == null,
    );
    unawaited(_repo.saveSnapshot(orderedNext));
  }

  void setViewMode(ShoppingViewMode mode) {
    if (state.mode == mode) return;
    unawaited(AppHaptics.light());
    state = state.copyWith(mode: mode);
  }

  void toggleThemeMode() {
    unawaited(AppHaptics.light());
    _commit(state.snapshot.copyWith(isDarkMode: !state.snapshot.isDarkMode));
  }

  void selectList(String listId) {
    unawaited(AppHaptics.light());
    _commit(state.snapshot.copyWith(activeListId: listId));
  }

  void switchCurrentUser(String userId) {
    unawaited(AppHaptics.light());
    final user = state.userById(userId);
    _commit(
      state.snapshot.copyWith(currentUserId: userId),
      syncEvent: 'Connecté en tant que ${user.displayName}',
    );
  }

  /// Synchronise l'utilisateur connecté depuis AuthController dans le foyer.
  void syncAuthenticatedUser({
    required String userId,
    required String displayName,
    required String email,
    required String colorHex,
  }) {
    final users = [...state.snapshot.users];
    final members = [...state.snapshot.members];
    final existingIdx = users.indexWhere((u) => u.id == userId);

    if (existingIdx >= 0) {
      users[existingIdx] = users[existingIdx].copyWith(
        displayName: displayName,
        email: email,
        colorHex: colorHex,
      );
    } else {
      users.add(
        AppUser(
          id: userId,
          displayName: displayName,
          email: email,
          colorHex: colorHex,
          subscriptionTier: PlanTier.free,
          createdAt: DateTime.now(),
        ),
      );
    }

    if (!members.any((m) => m.userId == userId)) {
      members.add(
        HouseholdMember(
          householdId: state.snapshot.household.id,
          userId: userId,
          role: HouseholdRole.member,
        ),
      );
    }

    _commit(
      state.snapshot.copyWith(
        users: users,
        members: members,
        currentUserId: userId,
      ),
    );
  }

  void updateCurrentUserProfile({
    required String displayName,
    required String colorHex,
  }) {
    final uid = state.snapshot.currentUserId;
    final cleanName = displayName.trim();
    if (cleanName.isEmpty) return;
    final users = state.snapshot.users
        .map((u) => u.id == uid
            ? u.copyWith(displayName: cleanName, colorHex: colorHex)
            : u)
        .toList();
    unawaited(AppHaptics.medium());
    _commit(
      state.snapshot.copyWith(users: users),
      syncEvent: 'Profil mis à jour',
    );
  }

  void removeUserAfterAccountDeletion(String userId) {
    final users = state.snapshot.users.where((u) => u.id != userId).toList();
    final members = state.snapshot.members.where((m) => m.userId != userId).toList();
    final fallbackId = users.isNotEmpty ? users.first.id : InitialSeed.camilleId;
    _commit(
      state.snapshot.copyWith(
        users: users,
        members: members,
        currentUserId: fallbackId,
      ),
    );
  }

  void toggleSubscriptionPreview() {
    final current = state.currentUser;
    final nextTier =
        current.subscriptionTier == PlanTier.free ? PlanTier.pro : PlanTier.free;
    final users = state.snapshot.users
        .map((u) => u.id == current.id ? u.copyWith(subscriptionTier: nextTier) : u)
        .toList();
    unawaited(AppHaptics.medium());
    _commit(
      state.snapshot.copyWith(users: users),
      syncEvent: nextTier == PlanTier.pro
          ? 'Aperçu Plan Pro activé'
          : 'Retour au Plan Free',
    );
  }

  /// Résout l'ID réel d'un rayon par mot-clé (compatible UUID Supabase et mode local).
  String categoryIdForKeyword(String keyword, {String fallbackKeyword = 'épicerie'}) =>
      _categoryIdMatching(keyword, fallbackKeyword: fallbackKeyword);

  String _categoryIdMatching(String keyword, {String fallbackKeyword = 'épicerie'}) {
    final kw = keyword.toLowerCase();
    for (final c in state.snapshot.categories) {
      if (c.name.toLowerCase().contains(kw)) return c.id;
    }
    final fb = fallbackKeyword.toLowerCase();
    for (final c in state.snapshot.categories) {
      if (c.name.toLowerCase().contains(fb)) return c.id;
    }
    return state.snapshot.categories.isNotEmpty
        ? state.snapshot.categories.first.id
        : 'cat_pantry';
  }

  /// Devine intelligemment le rayon d'un article saisi à la volée.
  String inferCategoryId(String name) {
    final n = name.toLowerCase();
    for (final p in state.snapshot.products) {
      if (p.name.toLowerCase() == n || n.contains(p.name.toLowerCase())) {
        return p.defaultCategoryId;
      }
    }
    if (RegExp(r'(pomme|banane|poire|orange|citron|tomate|salade|carotte|oignon|ail|avocat|légume|fruit|fraise|courgette|patate|brocoli|poivron|herbe)').hasMatch(n)) {
      return _categoryIdMatching('fruit');
    }
    if (RegExp(r'(pain|baguette|croissant|brioche|levain|boulanger)').hasMatch(n)) {
      return _categoryIdMatching('boulangerie');
    }
    if (RegExp(r'(lait|beurre|fromage|yaourt|crème|oeuf|œuf|comté|emmental|mozzarella|jambon)').hasMatch(n)) {
      return _categoryIdMatching('frais');
    }
    if (RegExp(r'(poulet|bœuf|boeuf|steak|saumon|poisson|thon|viande|porc|dinde|crevette)').hasMatch(n)) {
      return _categoryIdMatching('viande');
    }
    if (RegExp(r'(eau|jus|soda|bière|vin|café|thé|lait d|coca|boisson)').hasMatch(n)) {
      return _categoryIdMatching('boisson');
    }
    if (RegExp(r'(surgel|glace|sorbet|frite|petits pois|pizza surgel)').hasMatch(n)) {
      return _categoryIdMatching('surgel');
    }
    if (RegExp(r'(shampoing|savon|dentifrice|brosse|gel douche|déodorant|coton|hygiène|mouchoir|crème)').hasMatch(n)) {
      return _categoryIdMatching('hygiène');
    }
    if (RegExp(r'(lessive|éponge|liquide vaisselle|sac poubelle|essuie-tout|sopalin|papier toilette|javel|nettoyant)').hasMatch(n)) {
      return _categoryIdMatching('maison');
    }
    if (RegExp(r'(noël|noel|sapin|guirlande|réveillon)').hasMatch(n)) {
      return _categoryIdMatching('noël');
    }
    if (RegExp(r'(anniversaire|bougie|ballon|carte d’anniv)').hasMatch(n)) {
      return _categoryIdMatching('anniversaire');
    }
    if (RegExp(r'(cadeau|coffret|parfum|jouet|bon cadeau)').hasMatch(n)) {
      return _categoryIdMatching('cadeau');
    }
    return _categoryIdMatching('épicerie');
  }

  /// Ajoute (ou fusionne si déjà présent non coché) un article dans la liste active.
  void addItem({
    String? listId,
    required String name,
    String? categoryId,
    double quantity = 1,
    String unit = 'pièce',
    String? brand,
    double? unitPrice,
    String? store,
    String? note,
    String? productId,
    String? addedByUserId,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final targetListId = listId ?? state.activeList?.id;
    if (targetListId == null) return;

    final actorId = addedByUserId ?? state.snapshot.currentUserId;
    final actorRole = state.roleForUser(actorId);
    final requiresApproval = actorRole.isChild;
    final resolvedCategory = categoryId ?? inferCategoryId(trimmed);

    // Trouve ou crée le produit dans le catalogue intelligent
    final products = [...state.snapshot.products];
    Product? linkedProduct;
    if (productId != null) {
      final idx = products.indexWhere((p) => p.id == productId);
      if (idx >= 0) linkedProduct = products[idx];
    } else {
      final idx = products.indexWhere(
        (p) => p.name.toLowerCase() == trimmed.toLowerCase(),
      );
      if (idx >= 0) {
        linkedProduct = products[idx];
      } else {
        linkedProduct = Product(
          id: _newId('prod'),
          householdId: state.snapshot.household.id,
          name: trimmed,
          defaultCategoryId: resolvedCategory,
          defaultUnit: unit,
          defaultQuantity: quantity,
          brand: (brand != null && brand.trim().isNotEmpty) ? brand.trim() : null,
          defaultPrice: unitPrice,
          defaultStore: (store != null && store.trim().isNotEmpty) ? store.trim() : null,
          purchaseCount: 0,
        );
        products.add(linkedProduct);
        if (_cloud != null) unawaited(_cloud!.upsertProduct(linkedProduct));
      }
    }

    final resolvedBrand = (brand != null && brand.trim().isNotEmpty)
        ? brand.trim()
        : linkedProduct?.brand;
    final resolvedPrice = unitPrice ?? linkedProduct?.defaultPrice;
    final resolvedStore = (store != null && store.trim().isNotEmpty)
        ? store.trim()
        : linkedProduct?.defaultStore;
    final resolvedPhoto = linkedProduct?.photoUrl;

    final items = [...state.snapshot.items];
    final existingIdx = items.indexWhere(
      (i) =>
          i.listId == targetListId &&
          !i.isChecked &&
          i.name.toLowerCase() == trimmed.toLowerCase() &&
          i.unit == unit,
    );

    ShoppingListItem savedItem;
    if (existingIdx >= 0) {
      final current = items[existingIdx];
      savedItem = current.copyWith(
        quantity: current.quantity + quantity,
        brand: resolvedBrand ?? current.brand,
        unitPrice: resolvedPrice ?? current.unitPrice,
        store: resolvedStore ?? current.store,
        photoUrl: resolvedPhoto ?? current.photoUrl,
        note: (note != null && note.trim().isNotEmpty) ? note.trim() : current.note,
      );
      items[existingIdx] = savedItem;
    } else {
      savedItem = ShoppingListItem(
        id: _newId('item'),
        listId: targetListId,
        productId: linkedProduct?.id,
        name: trimmed,
        categoryId: resolvedCategory,
        quantity: quantity,
        unit: unit,
        brand: resolvedBrand,
        unitPrice: resolvedPrice,
        store: resolvedStore,
        photoUrl: resolvedPhoto,
        note: (note != null && note.trim().isNotEmpty) ? note.trim() : null,
        addedByUserId: actorId,
        approvalStatus: requiresApproval
            ? ItemApprovalStatus.pending
            : ItemApprovalStatus.approved,
        createdAt: DateTime.now(),
      );
      items.add(savedItem);
    }

    final actor = state.userById(actorId);
    final notif = _buildNotification(
      type: requiresApproval ? 'approval_needed' : 'item_added',
      title: requiresApproval
          ? '${actor.displayName} demande : $trimmed'
          : '${actor.displayName} a ajouté : $trimmed',
      body: AppUnits.formatQtyWithUnit(quantity, unit),
      listId: targetListId,
      actorUserId: actorId,
    );

    unawaited(AppHaptics.light());
    _commit(
      state.snapshot.copyWith(
        items: items,
        products: products,
        notifications: [notif, ...state.snapshot.notifications],
      ),
      syncEvent: requiresApproval
          ? 'Envoyé pour validation parentale'
          : null,
    );
    if (_cloud != null) {
      unawaited(_cloud!.upsertItem(savedItem));
      unawaited(_cloud!.insertNotification(notif));
    }
  }

  HouseholdNotification _buildNotification({
    required String type,
    required String title,
    String? body,
    String? listId,
    String? actorUserId,
  }) {
    final actor = actorUserId ?? state.snapshot.currentUserId;
    return HouseholdNotification(
      id: _newId('notif'),
      householdId: state.snapshot.household.id,
      actorUserId: actor,
      type: type,
      title: title,
      body: body,
      listId: listId,
      readBy: [actor],
      createdAt: DateTime.now(),
    );
  }

  void approveItem(String itemId) {
    final items = [...state.snapshot.items];
    final idx = items.indexWhere((i) => i.id == itemId);
    if (idx < 0) return;
    final now = DateTime.now();
    final updated = items[idx].copyWith(
      approvalStatus: ItemApprovalStatus.approved,
      approvedByUserId: state.snapshot.currentUserId,
      approvedAt: now,
    );
    items[idx] = updated;

    final notif = _buildNotification(
      type: 'item_approved',
      title: '${state.currentUser.displayName} a validé : ${updated.name}',
      body: AppUnits.formatQtyWithUnit(updated.quantity, updated.unit),
      listId: updated.listId,
    );
    unawaited(AppHaptics.success());
    _commit(
      state.snapshot.copyWith(
        items: items,
        notifications: [notif, ...state.snapshot.notifications],
      ),
      syncEvent: '« ${updated.name} » validé',
    );
    if (_cloud != null) {
      unawaited(_cloud!.upsertItem(updated));
      unawaited(_cloud!.insertNotification(notif));
    }
  }

  void rejectItem(String itemId) {
    final items = [...state.snapshot.items];
    final idx = items.indexWhere((i) => i.id == itemId);
    if (idx < 0) return;
    final target = items[idx];
    items.removeAt(idx);

    final notif = _buildNotification(
      type: 'item_rejected',
      title: '${state.currentUser.displayName} a refusé : ${target.name}',
      listId: target.listId,
    );
    unawaited(AppHaptics.medium());
    _commit(
      state.snapshot.copyWith(
        items: items,
        notifications: [notif, ...state.snapshot.notifications],
      ),
      syncEvent: '« ${target.name} » refusé',
    );
    if (_cloud != null) {
      unawaited(_cloud!.deleteItem(itemId));
      unawaited(_cloud!.insertNotification(notif));
    }
  }

  void updateMemberRole(String userId, HouseholdRole newRole) {
    final targetMember =
        state.snapshot.members.where((m) => m.userId == userId).firstOrNull;
    if (targetMember == null || targetMember.role == HouseholdRole.owner) return;
    final members = state.snapshot.members
        .map((m) => m.userId == userId ? m.copyWith(role: newRole) : m)
        .toList();
    unawaited(AppHaptics.light());
    _commit(
      state.snapshot.copyWith(members: members),
      syncEvent: 'Rôle mis à jour : ${newRole.label}',
    );
    if (_cloud != null) {
      unawaited(_cloud!.updateMemberRole(
        householdId: state.snapshot.household.id,
        userId: userId,
        role: newRole,
      ));
    }
  }

  void removeMember(String userId) {
    final targetMember =
        state.snapshot.members.where((m) => m.userId == userId).firstOrNull;
    if (targetMember == null || targetMember.role == HouseholdRole.owner) return;
    final name = state.userById(userId).displayName;
    final members =
        state.snapshot.members.where((m) => m.userId != userId).toList();
    unawaited(AppHaptics.medium());
    _commit(
      state.snapshot.copyWith(members: members),
      syncEvent: '$name retiré du foyer',
    );
    if (_cloud != null) {
      unawaited(_cloud!.removeMember(
        householdId: state.snapshot.household.id,
        userId: userId,
      ));
    }
  }

  Future<void> leaveHousehold() async {
    final uid = state.snapshot.currentUserId;
    final hhId = state.snapshot.household.id;
    if (_cloud != null) {
      await _cloud!.removeMember(householdId: hhId, userId: uid);
      _cloud!.unsubscribe();
    }
    await _repo.resetDemoData();
    await ref.read(authControllerProvider.notifier).signOut();
  }

  void markAllNotificationsRead() {
    final uid = state.snapshot.currentUserId;
    final changed = <HouseholdNotification>[];
    final updated = state.snapshot.notifications.map((n) {
      if (n.isReadBy(uid)) return n;
      final next = n.copyWith(readBy: [...n.readBy, uid]);
      changed.add(next);
      return next;
    }).toList();
    if (changed.isEmpty) return;
    _commit(state.snapshot.copyWith(notifications: updated));
    if (_cloud != null) {
      for (final n in changed) {
        unawaited(_cloud!.markNotificationRead(n.id, n.readBy));
      }
    }
  }

  void deleteNotification(String notifId) {
    final remaining = state.snapshot.notifications
        .where((n) => n.id != notifId)
        .toList();
    unawaited(AppHaptics.light());
    _commit(state.snapshot.copyWith(notifications: remaining));
    if (_cloud != null) {
      unawaited(_cloud!.deleteNotification(notifId));
    }
  }

  void clearAllNotifications() {
    if (state.snapshot.notifications.isEmpty) return;
    final hhId = state.snapshot.household.id;
    unawaited(AppHaptics.medium());
    _commit(
      state.snapshot.copyWith(notifications: const []),
      syncEvent: 'Notifications effacées',
    );
    if (_cloud != null && hhId.isNotEmpty) {
      unawaited(_cloud!.clearAllNotifications(hhId));
    }
  }

  void scheduleList(String listId, DateTime? date) {
    ShoppingList? updatedList;
    final lists = state.snapshot.lists.map((l) {
      if (l.id != listId) return l;
      updatedList = date == null
          ? l.copyWith(clearScheduledDate: true)
          : l.copyWith(scheduledDate: DateTime(date.year, date.month, date.day));
      return updatedList!;
    }).toList();
    unawaited(AppHaptics.light());
    _commit(state.snapshot.copyWith(lists: lists));
    if (_cloud != null && updatedList != null) {
      unawaited(_cloud!.upsertList(updatedList!));
    }
  }

  void setListRecurrence(String listId, ListRecurrence recurrence) {
    ShoppingList? updatedList;
    final today = DateTime.now();
    final lists = state.snapshot.lists.map((l) {
      if (l.id != listId) return l;
      updatedList = l.copyWith(
        recurrence: recurrence,
        scheduledDate: (recurrence != ListRecurrence.none && l.scheduledDate == null)
            ? DateTime(today.year, today.month, today.day)
            : l.scheduledDate,
      );
      return updatedList!;
    }).toList();
    unawaited(AppHaptics.light());
    _commit(state.snapshot.copyWith(lists: lists));
    if (_cloud != null && updatedList != null) {
      unawaited(_cloud!.upsertList(updatedList!));
    }
  }

  /// Marque une liste comme terminée : archive + notification + recrée l'occurrence suivante si récurrente.
  void completeList(String listId) {
    final target = state.snapshot.lists.where((l) => l.id == listId).firstOrNull;
    if (target == null) return;
    final now = DateTime.now();

    final lists = [...state.snapshot.lists];
    final items = [...state.snapshot.items];
    final tIdx = lists.indexWhere((l) => l.id == listId);
    final archived = target.copyWith(
      status: ShoppingListStatus.archived,
      completedAt: now,
    );
    lists[tIdx] = archived;

    ShoppingList? nextOccurrence;
    ShoppingList? existingNext;
    final newItems = <ShoppingListItem>[];
    if (target.isRecurring) {
      final base = target.scheduledDate ?? now;
      final nextDate = target.recurrence.nextDateFrom(base);

      // Anti-doublon : ne recrée pas l'occurrence suivante si elle existe déjà active !
      existingNext = lists.where((l) {
        if (l.id == listId || l.isArchived) return false;
        if (l.name.trim().toLowerCase() != target.name.trim().toLowerCase()) {
          return false;
        }
        if (l.visibility != target.visibility ||
            l.householdId != target.householdId) {
          return false;
        }
        if (nextDate == null || l.scheduledDate == null) return false;
        return l.scheduledDate!.year == nextDate.year &&
            l.scheduledDate!.month == nextDate.month &&
            l.scheduledDate!.day == nextDate.day;
      }).firstOrNull;

      if (existingNext == null) {
        final nextId = _newId('list');
        nextOccurrence = ShoppingList(
          id: nextId,
          householdId: target.householdId,
          ownerId: target.ownerId,
          visibility: target.visibility,
          name: target.name,
          kind: target.kind,
          status: ShoppingListStatus.active,
          scheduledDate: nextDate,
          recurrence: target.recurrence,
          colorHex: target.colorHex,
          createdAt: now,
        );
        lists.insert(0, nextOccurrence);

        final sourceItems =
            state.snapshot.items.where((i) => i.listId == listId && i.isApproved);
        for (final s in sourceItems) {
          newItems.add(
            ShoppingListItem(
              id: _newId('item'),
              listId: nextId,
              productId: s.productId,
              name: s.name,
              categoryId: s.categoryId,
              quantity: s.quantity,
              unit: s.unit,
              brand: s.brand,
              unitPrice: s.unitPrice,
              store: s.store,
              photoUrl: s.photoUrl,
              note: s.note,
              addedByUserId: state.snapshot.currentUserId,
              createdAt: now,
            ),
          );
        }
        items.addAll(newItems);
      }
    }

    final notif = _buildNotification(
      type: 'list_completed',
      title: '${state.currentUser.displayName} a terminé « ${target.name} »',
      body: nextOccurrence != null
          ? 'Prochaine occurrence planifiée (${target.recurrence.shortLabel})'
          : (existingNext != null
              ? 'Occurrence suivante déjà présente'
              : 'Liste archivée'),
      listId: nextOccurrence?.id ?? existingNext?.id ?? listId,
    );

    unawaited(AppHaptics.success());
    _commit(
      state.snapshot.copyWith(
        lists: lists,
        items: items,
        notifications: [notif, ...state.snapshot.notifications],
        activeListId:
            nextOccurrence?.id ?? existingNext?.id ?? state.snapshot.activeListId,
      ),
      syncEvent: nextOccurrence != null
          ? 'Courses terminées ! Prochaine liste créée.'
          : (existingNext != null
              ? 'Courses terminées ! La prochaine occurrence existe déjà.'
              : 'Courses terminées et archivées !'),
    );
    if (_cloud != null) {
      unawaited(_cloud!.upsertList(archived));
      if (nextOccurrence != null) {
        unawaited(_cloud!.upsertList(nextOccurrence).then((_) async {
          for (final it in newItems) {
            await _cloud!.upsertItem(it);
          }
        }));
      }
      unawaited(_cloud!.insertNotification(notif));
    }
  }

  /// Ajout en 1 tap depuis les Favoris / Les plus achetés (quantité habituelle pré-remplie).
  void addProductQuick(Product product, {String? listId}) {
    addItem(
      listId: listId,
      productId: product.id,
      name: product.name,
      categoryId: product.defaultCategoryId,
      quantity: product.defaultQuantity,
      unit: product.defaultUnit,
    );
  }

  /// Coche / décoche un article et met à jour purchase_count & last_purchased_at.
  void toggleItemChecked(String itemId) {
    final items = [...state.snapshot.items];
    final idx = items.indexWhere((i) => i.id == itemId);
    if (idx < 0) return;

    final item = items[idx];
    final nextChecked = !item.isChecked;
    final now = DateTime.now();

    items[idx] = nextChecked
        ? item.copyWith(
            isChecked: true,
            checkedByUserId: state.snapshot.currentUserId,
            checkedAt: now,
          )
        : item.copyWith(
            isChecked: false,
            clearChecked: true,
          );

    // Incrémente le compteur d'achats du produit lors du cochage
    final products = [...state.snapshot.products];
    if (nextChecked && item.productId != null) {
      final pIdx = products.indexWhere((p) => p.id == item.productId);
      if (pIdx >= 0) {
        final p = products[pIdx];
        products[pIdx] = p.copyWith(
          purchaseCount: p.purchaseCount + 1,
          lastPurchasedAt: now,
          defaultQuantity: item.quantity,
          defaultUnit: item.unit,
          defaultCategoryId: item.categoryId,
        );
      }
    }

    unawaited(nextChecked ? AppHaptics.success() : AppHaptics.light());
    _commit(state.snapshot.copyWith(items: items, products: products));
    if (_cloud != null) unawaited(_cloud!.upsertItem(items[idx]));
  }

  void updateItemQuantity(String itemId, double delta) {
    final items = [...state.snapshot.items];
    final idx = items.indexWhere((i) => i.id == itemId);
    if (idx < 0) return;

    final item = items[idx];
    final nextQty = item.quantity + delta;
    if (nextQty <= 0) {
      removeItem(itemId);
      return;
    }

    items[idx] = item.copyWith(quantity: double.parse(nextQty.toStringAsFixed(2)));
    unawaited(AppHaptics.light());
    _commit(state.snapshot.copyWith(items: items));
    if (_cloud != null) unawaited(_cloud!.upsertItem(items[idx]));
  }

  void updateItemDetails({
    required String itemId,
    required String name,
    required String categoryId,
    required double quantity,
    required String unit,
    String? brand,
    double? unitPrice,
    String? store,
    bool updateStore = false,
    String? photoUrl,
    bool updatePhoto = false,
    bool? needsVote,
    String? note,
  }) {
    final items = [...state.snapshot.items];
    final idx = items.indexWhere((i) => i.id == itemId);
    if (idx < 0) return;

    final trimmedNote = note?.trim();
    final trimmedBrand = brand?.trim();
    final trimmedStore = store?.trim();
    final updated = items[idx].copyWith(
      name: name.trim().isEmpty ? items[idx].name : name.trim(),
      categoryId: categoryId,
      quantity: quantity <= 0 ? 1 : quantity,
      unit: unit,
      brand: (trimmedBrand != null && trimmedBrand.isNotEmpty)
          ? trimmedBrand
          : null,
      clearBrand: trimmedBrand == null || trimmedBrand.isEmpty,
      unitPrice: unitPrice,
      clearPrice: unitPrice == null,
      store: updateStore
          ? ((trimmedStore != null && trimmedStore.isNotEmpty) ? trimmedStore : null)
          : items[idx].store,
      clearStore: updateStore && (trimmedStore == null || trimmedStore.isEmpty),
      photoUrl: updatePhoto ? photoUrl : items[idx].photoUrl,
      clearPhoto: updatePhoto && (photoUrl == null || photoUrl.isEmpty),
      needsVote: needsVote ?? items[idx].needsVote,
      note: (trimmedNote != null && trimmedNote.isNotEmpty) ? trimmedNote : null,
      clearNote: trimmedNote == null || trimmedNote.isEmpty,
    );
    items[idx] = updated;

    // Synchronise aussi le rayon/unité/marque/prix/magasin/photo par défaut du produit lié
    // (ne remplace jamais le rayon catalogue par une catégorie Personne / Événement).
    final products = [...state.snapshot.products];
    final targetCatKind = state.categoryById(updated.categoryId).kind;
    if (updated.productId != null) {
      final pIdx = products.indexWhere((p) => p.id == updated.productId);
      if (pIdx >= 0) {
        products[pIdx] = products[pIdx].copyWith(
          defaultCategoryId: targetCatKind == CategoryKind.aisle
              ? updated.categoryId
              : products[pIdx].defaultCategoryId,
          defaultUnit: updated.unit,
          defaultQuantity: updated.quantity,
          brand: updated.brand,
          clearBrand: updated.brand == null,
          defaultPrice: updated.unitPrice,
          clearPrice: updated.unitPrice == null,
          defaultStore: updateStore ? updated.store : products[pIdx].defaultStore,
          clearStore: updateStore && updated.store == null,
          photoUrl: updatePhoto ? updated.photoUrl : products[pIdx].photoUrl,
          clearPhoto: updatePhoto && updated.photoUrl == null,
        );
      }
    }

    unawaited(AppHaptics.medium());
    _commit(state.snapshot.copyWith(items: items, products: products));
    if (_cloud != null) {
      unawaited(_cloud!.upsertItem(updated));
      if (updated.productId != null) {
        final pIdx = products.indexWhere((p) => p.id == updated.productId);
        if (pIdx >= 0) unawaited(_cloud!.upsertProduct(products[pIdx]));
      }
    }
  }

  /// Met à jour rapidement la photo d'un article (et de son produit catalogue lié).
  void updateItemPhoto(String itemId, String? photoUrl) {
    final items = [...state.snapshot.items];
    final idx = items.indexWhere((i) => i.id == itemId);
    if (idx < 0) return;
    final clean = (photoUrl != null && photoUrl.isNotEmpty) ? photoUrl : null;
    final updated = items[idx].copyWith(
      photoUrl: clean,
      clearPhoto: clean == null,
    );
    items[idx] = updated;

    final products = [...state.snapshot.products];
    Product? updatedProduct;
    if (updated.productId != null) {
      final pIdx = products.indexWhere((p) => p.id == updated.productId);
      if (pIdx >= 0) {
        updatedProduct = products[pIdx].copyWith(
          photoUrl: clean,
          clearPhoto: clean == null,
        );
        products[pIdx] = updatedProduct;
      }
    }

    unawaited(AppHaptics.light());
    _commit(
      state.snapshot.copyWith(items: items, products: products),
      syncEvent: clean != null ? 'Photo ajoutée' : 'Photo retirée',
    );
    if (_cloud != null) {
      unawaited(_cloud!.upsertItem(updated));
      if (updatedProduct != null) unawaited(_cloud!.upsertProduct(updatedProduct));
    }
  }

  /// Demande ou retire une validation par vote (pouce vert / pouce rouge),
  /// optionnellement adressée à un membre précis (`targetUserId`).
  void toggleItemNeedsVote(
    String itemId,
    bool needsVote, {
    String? targetUserId,
  }) {
    final items = [...state.snapshot.items];
    final idx = items.indexWhere((i) => i.id == itemId);
    if (idx < 0) return;
    final updated = items[idx].copyWith(
      needsVote: needsVote,
      voteTargetUserId: needsVote ? targetUserId : null,
      clearVoteTarget: !needsVote || targetUserId == null,
    );
    items[idx] = updated;

    final targetName =
        targetUserId != null ? state.userById(targetUserId).displayName : null;

    final notifs = [...state.snapshot.notifications];
    HouseholdNotification? createdNotif;
    if (needsVote) {
      createdNotif = _buildNotification(
        type: 'approval_needed',
        title: targetName != null
            ? '${state.currentUser.displayName} demande l’avis de $targetName : ${updated.name}'
            : '${state.currentUser.displayName} demande votre avis : ${updated.name}',
        body: 'Votez 👍 ou 👎 dans la liste',
        listId: updated.listId,
      );
      notifs.insert(0, createdNotif);
    }

    unawaited(AppHaptics.light());
    _commit(
      state.snapshot.copyWith(items: items, notifications: notifs),
      syncEvent: needsVote
          ? (targetName != null
              ? 'Avis demandé à $targetName 👍👎'
              : 'Demande d’avis envoyée 👍👎')
          : null,
    );
    if (_cloud != null) {
      unawaited(_cloud!.upsertItem(updated));
      if (createdNotif != null) unawaited(_cloud!.insertNotification(createdNotif));
    }
  }

  /// Vote pouce vert ('up') ou pouce rouge ('down') d'un membre sur un article.
  void voteOnItem(String itemId, String vote) {
    final items = [...state.snapshot.items];
    final idx = items.indexWhere((i) => i.id == itemId);
    if (idx < 0) return;
    final current = items[idx];
    final uid = state.snapshot.currentUserId;
    final nextVotes = Map<String, String>.from(current.votes);
    final toggledOff = nextVotes[uid] == vote;
    if (toggledOff) {
      nextVotes.remove(uid);
    } else {
      nextVotes[uid] = vote;
    }

    final updated = current.copyWith(
      votes: nextVotes,
      needsVote: true,
    );
    items[idx] = updated;

    final notifs = [...state.snapshot.notifications];
    HouseholdNotification? createdNotif;
    if (!toggledOff) {
      createdNotif = _buildNotification(
        type: vote == 'up' ? 'item_approved' : 'item_rejected',
        title:
            '${state.currentUser.displayName} a voté ${vote == 'up' ? '👍' : '👎'} : ${updated.name}',
        listId: updated.listId,
      );
      notifs.insert(0, createdNotif);
    }

    unawaited(vote == 'up' ? AppHaptics.success() : AppHaptics.medium());
    _commit(
      state.snapshot.copyWith(items: items, notifications: notifs),
    );
    if (_cloud != null) {
      unawaited(_cloud!.upsertItem(updated));
      if (createdNotif != null) unawaited(_cloud!.insertNotification(createdNotif));
    }
  }

  void removeItem(String itemId) {
    final items = state.snapshot.items.where((i) => i.id != itemId).toList();
    unawaited(AppHaptics.medium());
    _commit(state.snapshot.copyWith(items: items));
    if (_cloud != null) unawaited(_cloud!.deleteItem(itemId));
  }

  void toggleFavoriteProduct(String productId) {
    Product? updatedProduct;
    final products = state.snapshot.products.map((p) {
      if (p.id != productId) return p;
      updatedProduct = p.copyWith(isFavorite: !p.isFavorite);
      return updatedProduct!;
    }).toList();
    unawaited(AppHaptics.light());
    _commit(state.snapshot.copyWith(products: products));
    if (_cloud != null && updatedProduct != null) {
      unawaited(_cloud!.upsertProduct(updatedProduct!));
    }
  }

  /// Crée un article dans le catalogue (sans quantité : la quantité est choisie dans Courses).
  Product? createCatalogProduct({
    required String name,
    required String categoryId,
    String defaultUnit = 'pièce',
    String? brand,
    double? defaultPrice,
    String? defaultStore,
    String? photoUrl,
    bool isFavorite = false,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;
    final cleanBrand = (brand != null && brand.trim().isNotEmpty)
        ? brand.trim()
        : null;
    final cleanStore = (defaultStore != null && defaultStore.trim().isNotEmpty)
        ? defaultStore.trim()
        : null;
    final cleanPhoto = (photoUrl != null && photoUrl.isNotEmpty)
        ? photoUrl
        : null;

    // Évite les doublons (insensible à la casse)
    final existing = state.snapshot.products
        .where((p) => p.name.toLowerCase() == trimmed.toLowerCase())
        .firstOrNull;
    if (existing != null) {
      final updated = existing.copyWith(
        name: trimmed,
        defaultCategoryId: categoryId,
        defaultUnit: defaultUnit,
        brand: cleanBrand,
        clearBrand: cleanBrand == null,
        defaultPrice: defaultPrice,
        clearPrice: defaultPrice == null,
        defaultStore: cleanStore,
        clearStore: cleanStore == null,
        photoUrl: cleanPhoto,
        clearPhoto: cleanPhoto == null,
        isFavorite: isFavorite,
      );
      final products = state.snapshot.products
          .map((p) => p.id == existing.id ? updated : p)
          .toList();
      unawaited(AppHaptics.medium());
      _commit(
        state.snapshot.copyWith(products: products),
        syncEvent: 'Article « $trimmed » mis à jour',
      );
      if (_cloud != null) unawaited(_cloud!.upsertProduct(updated));
      return updated;
    }

    final created = Product(
      id: _newId('prod'),
      householdId: state.snapshot.household.id,
      name: trimmed,
      defaultCategoryId: categoryId,
      defaultUnit: defaultUnit,
      defaultQuantity: 1,
      brand: cleanBrand,
      defaultPrice: defaultPrice,
      defaultStore: cleanStore,
      photoUrl: cleanPhoto,
      isFavorite: isFavorite,
      purchaseCount: 0,
    );
    unawaited(AppHaptics.success());
    _commit(
      state.snapshot.copyWith(products: [created, ...state.snapshot.products]),
      syncEvent: 'Article « $trimmed » ajouté au catalogue',
    );
    if (_cloud != null) unawaited(_cloud!.upsertProduct(created));
    return created;
  }

  void updateCatalogProduct({
    required String productId,
    required String name,
    required String categoryId,
    required String defaultUnit,
    String? brand,
    double? defaultPrice,
    String? defaultStore,
    String? photoUrl,
    required bool isFavorite,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final cleanBrand = (brand != null && brand.trim().isNotEmpty)
        ? brand.trim()
        : null;
    final cleanStore = (defaultStore != null && defaultStore.trim().isNotEmpty)
        ? defaultStore.trim()
        : null;
    final cleanPhoto = (photoUrl != null && photoUrl.isNotEmpty)
        ? photoUrl
        : null;
    final targetBefore =
        state.snapshot.products.where((p) => p.id == productId).firstOrNull;
    final oldNameLower = targetBefore?.name.trim().toLowerCase() ?? trimmed.toLowerCase();
    Product? updated;
    final products = state.snapshot.products.map((p) {
      if (p.id != productId) return p;
      updated = p.copyWith(
        name: trimmed,
        defaultCategoryId: categoryId,
        defaultUnit: defaultUnit,
        brand: cleanBrand,
        clearBrand: cleanBrand == null,
        defaultPrice: defaultPrice,
        clearPrice: defaultPrice == null,
        defaultStore: cleanStore,
        clearStore: cleanStore == null,
        photoUrl: cleanPhoto,
        clearPhoto: cleanPhoto == null,
        isFavorite: isFavorite,
      );
      return updated!;
    }).toList();

    // Propage immédiatement les modifications (magasin, marque, prix, photo, nom, rayon
    // hors listes Événement) aux articles non cochés déjà présents dans les listes actives.
    final activeListById = {
      for (final l in state.activeLists) l.id: l,
    };
    final changedItems = <ShoppingListItem>[];
    final items = state.snapshot.items.map((it) {
      final list = activeListById[it.listId];
      if (list == null || it.isChecked) return it;
      final matches = it.productId == productId ||
          (it.productId == null && it.name.trim().toLowerCase() == oldNameLower);
      if (!matches) return it;
      final synced = it.copyWith(
        name: trimmed,
        categoryId: list.isEvent ? it.categoryId : categoryId,
        brand: cleanBrand,
        clearBrand: cleanBrand == null,
        unitPrice: defaultPrice,
        clearPrice: defaultPrice == null,
        store: cleanStore,
        clearStore: cleanStore == null,
        photoUrl: cleanPhoto,
        clearPhoto: cleanPhoto == null,
      );
      changedItems.add(synced);
      return synced;
    }).toList();

    unawaited(AppHaptics.medium());
    _commit(
      state.snapshot.copyWith(products: products, items: items),
      syncEvent: changedItems.isNotEmpty
          ? 'Article « $trimmed » mis à jour (${changedItems.length} dans vos listes)'
          : 'Article « $trimmed » modifié',
    );
    if (_cloud != null && updated != null) {
      unawaited(_cloud!.upsertProduct(updated!));
      for (final it in changedItems) {
        unawaited(_cloud!.upsertItem(it));
      }
    }
  }

  /// Bascule un article courant prédéfini dans "Mes articles" (ajout / retrait).
  void toggleCommonArticle(CommonArticleTemplate template) {
    final existing = state.snapshot.products
        .where((p) => p.name.toLowerCase() == template.name.toLowerCase())
        .firstOrNull;
    if (existing != null) {
      deleteCatalogProduct(existing.id);
    } else {
      final catId = categoryIdForKeyword(template.categoryKeyword);
      createCatalogProduct(
        name: template.name,
        categoryId: catId,
        defaultUnit: template.defaultUnit,
      );
    }
  }

  /// Ajoute d'un coup tous les articles prédéfinis manquants d'une liste filtrée.
  void addCommonArticlesBatch(List<CommonArticleTemplate> templates) {
    final existingNames = state.snapshot.products
        .map((p) => p.name.toLowerCase())
        .toSet();
    final created = <Product>[];
    for (final t in templates) {
      if (existingNames.contains(t.name.toLowerCase())) continue;
      final catId = categoryIdForKeyword(t.categoryKeyword);
      created.add(
        Product(
          id: _newId('prod'),
          householdId: state.snapshot.household.id,
          name: t.name,
          defaultCategoryId: catId,
          defaultUnit: t.defaultUnit,
          defaultQuantity: 1,
          purchaseCount: 0,
        ),
      );
      existingNames.add(t.name.toLowerCase());
    }
    if (created.isEmpty) return;
    unawaited(AppHaptics.success());
    _commit(
      state.snapshot.copyWith(products: [...created, ...state.snapshot.products]),
      syncEvent: '${created.length} article${created.length > 1 ? 's' : ''} ajouté${created.length > 1 ? 's' : ''}',
    );
    if (_cloud != null) {
      for (final p in created) {
        unawaited(_cloud!.upsertProduct(p));
      }
    }
  }

  void deleteCatalogProduct(String productId) {
    final target =
        state.snapshot.products.where((p) => p.id == productId).firstOrNull;
    if (target == null) return;
    final targetName = target.name.trim().toLowerCase();
    final products =
        state.snapshot.products.where((p) => p.id != productId).toList();
    final removedItems = state.snapshot.items
        .where((i) =>
            i.productId == productId ||
            (i.productId == null && i.name.trim().toLowerCase() == targetName))
        .toList();
    final removedIds = removedItems.map((i) => i.id).toSet();
    final remainingItems =
        state.snapshot.items.where((i) => !removedIds.contains(i.id)).toList();

    unawaited(AppHaptics.medium());
    _commit(
      state.snapshot.copyWith(products: products, items: remainingItems),
      syncEvent: removedItems.isNotEmpty
          ? '« ${target.name} » supprimé (${removedItems.length} retiré${removedItems.length > 1 ? 's' : ''} des listes)'
          : 'Article « ${target.name} » supprimé',
    );
    if (_cloud != null) {
      unawaited(
        _cloud!.deleteProduct(
          productId,
          linkedItemIds: removedIds.toList(),
        ),
      );
    }
  }

  void uncheckAllInActiveList() {
    final activeId = state.activeList?.id;
    if (activeId == null) return;
    final changed = <ShoppingListItem>[];
    final items = state.snapshot.items.map((i) {
      if (i.listId == activeId && i.isChecked) {
        final u = i.copyWith(isChecked: false, clearChecked: true);
        changed.add(u);
        return u;
      }
      return i;
    }).toList();
    unawaited(AppHaptics.medium());
    _commit(state.snapshot.copyWith(items: items));
    if (_cloud != null) {
      for (final c in changed) {
        unawaited(_cloud!.upsertItem(c));
      }
    }
  }

  /// Crée une nouvelle liste (perso ou partagée, courses ou événement/cadeaux).
  String? createList({
    required String name,
    required ShoppingListVisibility visibility,
    ShoppingListKind kind = ShoppingListKind.shopping,
    DateTime? scheduledDate,
    String? colorHex,
    List<Product> preselectedProducts = const [],
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;

    final entitlements = state.currentUser.entitlements;
    if (state.activeLists.length >= entitlements.maxActiveLists) {
      return null;
    }

    final newId = _newId('list');
    final now = DateTime.now();
    final newList = ShoppingList(
      id: newId,
      householdId: visibility == ShoppingListVisibility.household
          ? state.snapshot.household.id
          : null,
      ownerId: state.snapshot.currentUserId,
      visibility: visibility,
      name: trimmed,
      kind: kind,
      status: ShoppingListStatus.active,
      scheduledDate: scheduledDate,
      colorHex: colorHex?.toUpperCase(),
      createdAt: now,
    );

    final newItems = preselectedProducts
        .map(
          (p) => ShoppingListItem(
            id: _newId('item'),
            listId: newId,
            productId: p.id,
            name: p.name,
            categoryId: p.defaultCategoryId,
            quantity: p.defaultQuantity,
            unit: p.defaultUnit,
            addedByUserId: state.snapshot.currentUserId,
            createdAt: now,
          ),
        )
        .toList();

    unawaited(AppHaptics.success());
    _commit(
      state.snapshot.copyWith(
        lists: [newList, ...state.snapshot.lists],
        items: [...state.snapshot.items, ...newItems],
        activeListId: newId,
      ),
      syncEvent: 'Liste "$trimmed" créée',
    );
    if (_cloud != null) {
      unawaited(_cloud!.upsertList(newList).then((_) async {
        for (final it in newItems) {
          await _cloud!.upsertItem(it);
        }
      }));
    }
    return newId;
  }

  void updateListKind(String listId, ShoppingListKind kind) {
    ShoppingList? updatedList;
    final lists = state.snapshot.lists.map((l) {
      if (l.id != listId) return l;
      updatedList = l.copyWith(kind: kind);
      return updatedList!;
    }).toList();
    if (updatedList == null) return;
    _commit(state.snapshot.copyWith(lists: lists));
    if (_cloud != null) {
      unawaited(_cloud!.upsertList(updatedList!));
    }
  }

  void updateListColor(String listId, String? colorHex) {
    ShoppingList? updatedList;
    final cleanHex = (colorHex != null && colorHex.trim().isNotEmpty)
        ? colorHex.trim().toUpperCase()
        : null;
    final lists = state.snapshot.lists.map((l) {
      if (l.id != listId) return l;
      updatedList = cleanHex == null
          ? l.copyWith(clearColorHex: true)
          : l.copyWith(colorHex: cleanHex);
      return updatedList!;
    }).toList();
    if (updatedList == null) return;
    unawaited(AppHaptics.light());
    _commit(state.snapshot.copyWith(lists: lists));
    if (_cloud != null && updatedList != null) {
      unawaited(_cloud!.upsertList(updatedList!));
    }
  }

  void toggleArchiveList(String listId) {
    ShoppingList? updatedList;
    final lists = state.snapshot.lists.map((l) {
      if (l.id != listId) return l;
      if (l.isArchived) {
        updatedList = l.copyWith(status: ShoppingListStatus.active, clearCompletedAt: true);
      } else {
        updatedList = l.copyWith(status: ShoppingListStatus.archived, completedAt: DateTime.now());
      }
      return updatedList!;
    }).toList();
    unawaited(AppHaptics.medium());
    _commit(state.snapshot.copyWith(lists: lists));
    if (_cloud != null && updatedList != null) {
      unawaited(_cloud!.upsertList(updatedList!));
    }
  }

  /// Supprime définitivement une liste et ses articles (cascade sur Supabase).
  void deleteList(String listId) {
    final target = state.snapshot.lists.where((l) => l.id == listId).firstOrNull;
    if (target == null) return;

    final remainingLists =
        state.snapshot.lists.where((l) => l.id != listId).toList();
    final remainingItems =
        state.snapshot.items.where((i) => i.listId != listId).toList();

    var nextActiveId = state.snapshot.activeListId;
    if (nextActiveId == listId) {
      final firstActive = remainingLists.where((l) => !l.isArchived).firstOrNull;
      nextActiveId = firstActive?.id ??
          (remainingLists.isNotEmpty ? remainingLists.first.id : '');
    }

    unawaited(AppHaptics.medium());
    _commit(
      state.snapshot.copyWith(
        lists: remainingLists,
        items: remainingItems,
        activeListId: nextActiveId,
      ),
      syncEvent: 'Liste « ${target.name} » supprimée',
    );
    if (_cloud != null) {
      unawaited(_cloud!.deleteList(listId));
    }
  }

  void reorderCategories(int oldIndex, int newIndex) {
    final sorted = state.sortedCategories;
    final moved = sorted.removeAt(oldIndex);
    sorted.insert(newIndex, moved);
    final updated = [
      for (var i = 0; i < sorted.length; i++) sorted[i].copyWith(sortOrder: i),
    ];
    unawaited(AppHaptics.light());
    _commit(state.snapshot.copyWith(categories: updated));
    if (_cloud != null) {
      unawaited(_cloud!.saveCategoryOrders(state.snapshot.household.id, updated));
    }
  }

  void addCustomCategory({
    required String name,
    required String iconName,
    required String colorHex,
    CategoryKind kind = CategoryKind.aisle,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final nextOrder = state.snapshot.categories.length;
    final newCat = ShoppingCategory(
      id: _newId('cat'),
      householdId: state.snapshot.household.id,
      name: trimmed,
      iconName: iconName,
      colorHex: colorHex.toUpperCase(),
      sortOrder: nextOrder,
      kind: kind,
    );
    unawaited(AppHaptics.success());
    _commit(
      state.snapshot.copyWith(categories: [...state.snapshot.categories, newCat]),
      syncEvent: 'Catégorie « $trimmed » créée',
    );
    if (_cloud != null) unawaited(_cloud!.insertCustomCategory(newCat));
  }

  void updateCategory({
    required String categoryId,
    required String name,
    required String iconName,
    required String colorHex,
    CategoryKind? kind,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    ShoppingCategory? updatedCat;
    final categories = state.snapshot.categories.map((c) {
      if (c.id != categoryId) return c;
      updatedCat = c.copyWith(
        name: trimmed,
        iconName: iconName,
        colorHex: colorHex.toUpperCase(),
        kind: kind ?? c.kind,
      );
      return updatedCat!;
    }).toList();
    if (updatedCat == null) return;
    unawaited(AppHaptics.medium());
    _commit(
      state.snapshot.copyWith(categories: categories),
      syncEvent: 'Catégorie « $trimmed » mise à jour',
    );
    if (_cloud != null) {
      unawaited(
        _cloud!.updateCategory(
          householdId: state.snapshot.household.id,
          category: updatedCat!,
        ),
      );
    }
  }

  /// Supprime (ou masque pour ce foyer si global) un rayon et réaffecte ses
  /// articles et éléments de liste vers le rayon de repli.
  bool deleteCategory(String categoryId) {
    final sorted = state.sortedCategories;
    if (sorted.length <= 1) return false;
    final target = sorted.where((c) => c.id == categoryId).firstOrNull;
    if (target == null) return false;

    final remaining = sorted.where((c) => c.id != categoryId).toList();
    final sameKind = remaining.where((c) => c.kind == target.kind).toList();
    final fallbackPool = sameKind.isNotEmpty ? sameKind : remaining;
    final fallback = fallbackPool.firstWhere(
      (c) => target.kind == CategoryKind.aisle &&
          c.name.toLowerCase().contains('épicerie'),
      orElse: () => fallbackPool.first,
    );

    final reindexed = [
      for (var i = 0; i < remaining.length; i++) remaining[i].copyWith(sortOrder: i),
    ];

    final changedProducts = <Product>[];
    final products = state.snapshot.products.map((p) {
      if (p.defaultCategoryId != categoryId) return p;
      final updated = p.copyWith(defaultCategoryId: fallback.id);
      changedProducts.add(updated);
      return updated;
    }).toList();

    final changedItems = <ShoppingListItem>[];
    final items = state.snapshot.items.map((it) {
      if (it.categoryId != categoryId) return it;
      final updated = it.copyWith(categoryId: fallback.id);
      changedItems.add(updated);
      return updated;
    }).toList();

    unawaited(AppHaptics.medium());
    _commit(
      state.snapshot.copyWith(
        categories: reindexed,
        products: products,
        items: items,
      ),
      syncEvent: target.kind == CategoryKind.person
          ? 'Personne « ${target.name} » supprimée'
          : 'Rayon « ${target.name} » supprimé',
    );

    if (_cloud != null) {
      final hhId = state.snapshot.household.id;
      unawaited(() async {
        for (final p in changedProducts) {
          await _cloud!.upsertProduct(p);
        }
        for (final it in changedItems) {
          await _cloud!.upsertItem(it);
        }
        await _cloud!.deleteOrHideCategory(
          householdId: hhId,
          category: target,
        );
        await _cloud!.saveCategoryOrders(hhId, reindexed);
      }());
    }
    return true;
  }

  void renameHousehold(String newName) {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    final updated = state.snapshot.household.copyWith(name: trimmed);
    _commit(state.snapshot.copyWith(household: updated));
    if (_cloud != null) unawaited(_cloud!.updateHousehold(updated));
  }

  void regenerateInviteCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rand = Random();
    final code = List.generate(6, (_) => chars[rand.nextInt(chars.length)]).join();
    final updated = state.snapshot.household.copyWith(inviteCode: code);
    unawaited(AppHaptics.medium());
    _commit(
      state.snapshot.copyWith(household: updated),
      syncEvent: 'Nouveau code : $code',
    );
    if (_cloud != null) unawaited(_cloud!.updateHousehold(updated));
  }

  /// Envoie une demande d'adhésion à un autre foyer via son code d'invitation.
  Future<String?> requestJoinByCode(String code) async {
    final clean = code.trim().toUpperCase();
    if (clean.length < 4) return 'Saisissez un code d’invitation valide.';
    final cloud = _cloud;
    if (cloud == null) {
      return 'La validation de foyer nécessite la connexion Supabase.';
    }
    try {
      await cloud.requestJoinHouseholdByCode(clean);
      return null;
    } catch (e) {
      return e.toString().replaceFirst('Exception: ', '');
    }
  }

  /// Accepte une demande d'adhésion (profil Adulte ou Enfant).
  Future<void> approveJoinRequest(
    String requestId, {
    HouseholdRole role = HouseholdRole.member,
  }) async {
    final cloud = _cloud;
    if (cloud == null) return;
    try {
      await cloud.approveJoinRequest(requestId, role: role);
      unawaited(AppHaptics.success());
      await refreshFromCloud();
      state = state.copyWith(
        lastSyncEvent:
            'Demande acceptée (${role.isChild ? 'Enfant' : 'Adulte'})',
      );
    } catch (e) {
      state = state.copyWith(
        lastSyncEvent: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  /// Refuse une demande d'adhésion.
  Future<void> rejectJoinRequest(String requestId) async {
    final cloud = _cloud;
    if (cloud == null) return;
    try {
      await cloud.rejectJoinRequest(requestId);
      unawaited(AppHaptics.medium());
      await refreshFromCloud();
      state = state.copyWith(lastSyncEvent: 'Demande refusée');
    } catch (e) {
      state = state.copyWith(
        lastSyncEvent: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  /// Simule un ajout distant d'un autre membre du foyer (démo temps réel sans backend).
  void simulateRemoteMemberAddition() {
    final other = state.snapshot.users.firstWhere(
      (u) => u.id != state.snapshot.currentUserId,
      orElse: () => state.currentUser,
    );
    final candidates = state.snapshot.products
        .where(
          (p) => !state.uncheckedItems.any(
            (i) => i.name.toLowerCase() == p.name.toLowerCase(),
          ),
        )
        .toList();
    final product = candidates.isNotEmpty
        ? candidates[Random().nextInt(candidates.length)]
        : state.snapshot.products.first;

    addItem(
      productId: product.id,
      name: product.name,
      categoryId: product.defaultCategoryId,
      quantity: product.defaultQuantity,
      unit: product.defaultUnit,
      addedByUserId: other.id,
    );
    state = state.copyWith(
      lastSyncEvent: '${other.displayName} a ajouté « ${product.name} »',
    );
  }

  void clearSyncEvent() {
    state = state.copyWith(clearSyncEvent: true);
  }

  Future<void> resetDemoData() async {
    await _repo.resetDemoData();
    final fresh = InitialSeed.create();
    state = ShoppingState(
      snapshot: fresh,
      mode: ShoppingViewMode.preparation,
      isLoading: false,
      lastSyncEvent: 'Données de démonstration réinitialisées',
    );
  }
}
