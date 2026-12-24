import '../../core/constants/feature_flags.dart';
import '../models/ai_request.dart';
import '../models/app_user.dart';
import '../models/category.dart';
import '../models/household.dart';
import '../models/household_notification.dart';
import '../models/join_request.dart';
import '../models/product.dart';
import '../models/recipe.dart';
import '../models/shopping_list.dart';
import '../models/shopping_list_item.dart';

/// Snapshot complet de l'état de l'application (sérialisé localement en JSON).
class AppSnapshot {
  const AppSnapshot({
    required this.currentUserId,
    required this.users,
    required this.household,
    required this.members,
    required this.categories,
    required this.products,
    required this.lists,
    required this.items,
    this.notifications = const [],
    this.pendingJoinRequests = const [],
    this.aiRequests = const [],
    this.recipes = const [],
    required this.activeListId,
    required this.isDarkMode,
  });

  final String currentUserId;
  final List<AppUser> users;
  final Household household;
  final List<HouseholdMember> members;
  final List<ShoppingCategory> categories;
  final List<Product> products;
  final List<ShoppingList> lists;
  final List<ShoppingListItem> items;
  final List<HouseholdNotification> notifications;
  final List<JoinRequest> pendingJoinRequests;
  final List<AiRequest> aiRequests;
  final List<Recipe> recipes;
  final String activeListId;
  final bool isDarkMode;

  /// Snapshot vide utilisé en mode Supabase Cloud (zéro membre/donnée démo).
  factory AppSnapshot.empty({bool isDarkMode = false}) => AppSnapshot(
        currentUserId: '',
        users: const [],
        household: Household(
          id: '',
          name: 'Mon foyer',
          inviteCode: '',
          ownerId: '',
          createdAt: DateTime.fromMillisecondsSinceEpoch(0),
        ),
        members: const [],
        categories: const [],
        products: const [],
        lists: const [],
        items: const [],
        notifications: const [],
        activeListId: '',
        isDarkMode: isDarkMode,
      );

  AppSnapshot copyWith({
    String? currentUserId,
    List<AppUser>? users,
    Household? household,
    List<HouseholdMember>? members,
    List<ShoppingCategory>? categories,
    List<Product>? products,
    List<ShoppingList>? lists,
    List<ShoppingListItem>? items,
    List<HouseholdNotification>? notifications,
    List<JoinRequest>? pendingJoinRequests,
    List<AiRequest>? aiRequests,
    List<Recipe>? recipes,
    String? activeListId,
    bool? isDarkMode,
  }) {
    return AppSnapshot(
      currentUserId: currentUserId ?? this.currentUserId,
      users: users ?? this.users,
      household: household ?? this.household,
      members: members ?? this.members,
      categories: categories ?? this.categories,
      products: products ?? this.products,
      lists: lists ?? this.lists,
      items: items ?? this.items,
      notifications: notifications ?? this.notifications,
      pendingJoinRequests: pendingJoinRequests ?? this.pendingJoinRequests,
      aiRequests: aiRequests ?? this.aiRequests,
      recipes: recipes ?? this.recipes,
      activeListId: activeListId ?? this.activeListId,
      isDarkMode: isDarkMode ?? this.isDarkMode,
    );
  }

  Map<String, dynamic> toJson() => {
        'current_user_id': currentUserId,
        'users': users.map((u) => u.toJson()).toList(),
        'household': household.toJson(),
        'members': members.map((m) => m.toJson()).toList(),
        'categories': categories.map((c) => c.toJson()).toList(),
        'products': products.map((p) => p.toJson()).toList(),
        'lists': lists.map((l) => l.toJson()).toList(),
        'items': items.map((i) => i.toJson()).toList(),
        'notifications': notifications.map((n) => n.toJson()).toList(),
        'ai_requests': aiRequests.map((r) => r.toJson()).toList(),
        'recipes': recipes.map((r) => r.toJson()).toList(),
        'active_list_id': activeListId,
        'is_dark_mode': isDarkMode,
      };

  factory AppSnapshot.fromJson(Map<String, dynamic> json) {
    final lists = (json['lists'] as List<dynamic>)
        .map((e) => ShoppingList.fromJson(e as Map<String, dynamic>))
        .toList();
    return AppSnapshot(
      currentUserId: json['current_user_id'] as String,
      users: (json['users'] as List<dynamic>)
          .map((e) => AppUser.fromJson(e as Map<String, dynamic>))
          .toList(),
      household: Household.fromJson(json['household'] as Map<String, dynamic>),
      members: (json['members'] as List<dynamic>)
          .map((e) => HouseholdMember.fromJson(e as Map<String, dynamic>))
          .toList(),
      categories: (json['categories'] as List<dynamic>)
          .map((e) => ShoppingCategory.fromJson(e as Map<String, dynamic>))
          .toList(),
      products: (json['products'] as List<dynamic>)
          .map((e) => Product.fromJson(e as Map<String, dynamic>))
          .toList(),
      lists: lists,
      items: (json['items'] as List<dynamic>)
          .map((e) => ShoppingListItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      notifications: (json['notifications'] as List<dynamic>? ?? const [])
          .map((e) => HouseholdNotification.fromJson(e as Map<String, dynamic>))
          .toList(),
      aiRequests: (json['ai_requests'] as List<dynamic>? ?? const [])
          .map((e) => AiRequest.fromJson(e as Map<String, dynamic>))
          .toList(),
      recipes: (json['recipes'] as List<dynamic>? ?? const [])
          .map((e) => Recipe.fromJson(e as Map<String, dynamic>))
          .toList(),
      activeListId: json['active_list_id'] as String? ?? (lists.isNotEmpty ? lists.first.id : ''),
      isDarkMode: json['is_dark_mode'] as bool? ?? false,
    );
  }
}

class InitialSeed {
  InitialSeed._();

  static const String camilleId = 'user_camille';
  static const String lucasId = 'user_lucas';
  static const String householdId = 'hh_maison';
  static const String weeklyListId = 'list_semaine';
  static const String personalListId = 'list_perso';
  static const String archivedListId = 'list_archive';

  static AppSnapshot create() {
    final now = DateTime.now();

    final users = [
      AppUser(
        id: camilleId,
        displayName: 'Camille',
        email: 'camille@panierduo.fr',
        colorHex: '#10B981',
        subscriptionTier: PlanTier.free,
        createdAt: now.subtract(const Duration(days: 60)),
      ),
      AppUser(
        id: lucasId,
        displayName: 'Lucas',
        email: 'lucas@panierduo.fr',
        colorHex: '#38BDF8',
        subscriptionTier: PlanTier.free,
        createdAt: now.subtract(const Duration(days: 58)),
      ),
    ];

    final household = Household(
      id: householdId,
      name: 'Appartement Lyon',
      inviteCode: 'LYON42',
      ownerId: camilleId,
      createdAt: now.subtract(const Duration(days: 60)),
    );

    final members = const [
      HouseholdMember(
        householdId: householdId,
        userId: camilleId,
        role: HouseholdRole.owner,
      ),
      HouseholdMember(
        householdId: householdId,
        userId: lucasId,
        role: HouseholdRole.member,
      ),
    ];

    final categories = const [
      ShoppingCategory(id: 'cat_produce', name: 'Fruits & Légumes', iconName: 'eco', colorHex: '#22C55E', sortOrder: 0),
      ShoppingCategory(id: 'cat_bakery', name: 'Boulangerie', iconName: 'bakery_dining', colorHex: '#F59E0B', sortOrder: 1),
      ShoppingCategory(id: 'cat_fresh', name: 'Frais & Crèmerie', iconName: 'egg', colorHex: '#38BDF8', sortOrder: 2),
      ShoppingCategory(id: 'cat_meat', name: 'Viandes & Poissons', iconName: 'set_meal', colorHex: '#FB7185', sortOrder: 3),
      ShoppingCategory(id: 'cat_pantry', name: 'Épicerie', iconName: 'inventory_2', colorHex: '#A78BFA', sortOrder: 4),
      ShoppingCategory(id: 'cat_drinks', name: 'Boissons', iconName: 'local_bar', colorHex: '#2DD4BF', sortOrder: 5),
      ShoppingCategory(id: 'cat_frozen', name: 'Surgelés', iconName: 'ac_unit', colorHex: '#60A5FA', sortOrder: 6),
      ShoppingCategory(id: 'cat_hygiene', name: 'Hygiène & Beauté', iconName: 'spa', colorHex: '#F472B6', sortOrder: 7),
      ShoppingCategory(id: 'cat_home', name: 'Maison & Entretien', iconName: 'cleaning_services', colorHex: '#94A3B8', sortOrder: 8),
    ];

    final products = [
      Product(id: 'prod_bananes', householdId: householdId, name: 'Bananes', defaultCategoryId: 'cat_produce', defaultUnit: 'kg', defaultQuantity: 1, isFavorite: true, purchaseCount: 24, lastPurchasedAt: now.subtract(const Duration(days: 3))),
      Product(id: 'prod_avocats', householdId: householdId, name: 'Avocats', defaultCategoryId: 'cat_produce', defaultUnit: 'pièce', defaultQuantity: 3, isFavorite: true, purchaseCount: 16, lastPurchasedAt: now.subtract(const Duration(days: 4))),
      Product(id: 'prod_tomates', householdId: householdId, name: 'Tomates cerises', defaultCategoryId: 'cat_produce', defaultUnit: 'pack', defaultQuantity: 1, purchaseCount: 14, lastPurchasedAt: now.subtract(const Duration(days: 6))),
      Product(id: 'prod_epinards', householdId: householdId, name: 'Épinards frais', defaultCategoryId: 'cat_produce', defaultUnit: 'sachet', defaultQuantity: 1, purchaseCount: 8, lastPurchasedAt: now.subtract(const Duration(days: 7))),
      Product(id: 'prod_pain', householdId: householdId, name: 'Pain au levain', defaultCategoryId: 'cat_bakery', defaultUnit: 'pièce', defaultQuantity: 1, isFavorite: true, purchaseCount: 22, lastPurchasedAt: now.subtract(const Duration(days: 2))),
      Product(id: 'prod_lait', householdId: householdId, name: 'Lait demi-écrémé', defaultCategoryId: 'cat_fresh', defaultUnit: 'L', defaultQuantity: 2, isFavorite: true, purchaseCount: 27, lastPurchasedAt: now.subtract(const Duration(days: 3))),
      Product(id: 'prod_oeufs', householdId: householdId, name: 'Œufs bio', defaultCategoryId: 'cat_fresh', defaultUnit: 'boîte', defaultQuantity: 1, isFavorite: true, purchaseCount: 19, lastPurchasedAt: now.subtract(const Duration(days: 5))),
      Product(id: 'prod_yaourts', householdId: householdId, name: 'Yaourts nature', defaultCategoryId: 'cat_fresh', defaultUnit: 'pack', defaultQuantity: 1, purchaseCount: 15, lastPurchasedAt: now.subtract(const Duration(days: 6))),
      Product(id: 'prod_comte', householdId: householdId, name: 'Comté 12 mois', defaultCategoryId: 'cat_fresh', defaultUnit: 'g', defaultQuantity: 250, purchaseCount: 10, lastPurchasedAt: now.subtract(const Duration(days: 10))),
      Product(id: 'prod_poulet', householdId: householdId, name: 'Filets de poulet', defaultCategoryId: 'cat_meat', defaultUnit: 'g', defaultQuantity: 500, purchaseCount: 12, lastPurchasedAt: now.subtract(const Duration(days: 6))),
      Product(id: 'prod_saumon', householdId: householdId, name: 'Pavés de saumon', defaultCategoryId: 'cat_meat', defaultUnit: 'pièce', defaultQuantity: 2, purchaseCount: 7, lastPurchasedAt: now.subtract(const Duration(days: 12))),
      Product(id: 'prod_pates', householdId: householdId, name: 'Pâtes complètes', defaultCategoryId: 'cat_pantry', defaultUnit: 'sachet', defaultQuantity: 2, isFavorite: true, purchaseCount: 18, lastPurchasedAt: now.subtract(const Duration(days: 8))),
      Product(id: 'prod_cafe', householdId: householdId, name: 'Café en grains', defaultCategoryId: 'cat_pantry', defaultUnit: 'sachet', defaultQuantity: 1, isFavorite: true, purchaseCount: 11, lastPurchasedAt: now.subtract(const Duration(days: 14))),
      Product(id: 'prod_huile', householdId: householdId, name: 'Huile d’olive', defaultCategoryId: 'cat_pantry', defaultUnit: 'L', defaultQuantity: 1, purchaseCount: 6, lastPurchasedAt: now.subtract(const Duration(days: 22))),
      Product(id: 'prod_riz', householdId: householdId, name: 'Riz basmati', defaultCategoryId: 'cat_pantry', defaultUnit: 'kg', defaultQuantity: 1, purchaseCount: 9, lastPurchasedAt: now.subtract(const Duration(days: 11))),
      Product(id: 'prod_eau', householdId: householdId, name: 'Eau pétillante', defaultCategoryId: 'cat_drinks', defaultUnit: 'pack', defaultQuantity: 1, purchaseCount: 17, lastPurchasedAt: now.subtract(const Duration(days: 4))),
      Product(id: 'prod_jus', householdId: householdId, name: 'Jus d’orange', defaultCategoryId: 'cat_drinks', defaultUnit: 'L', defaultQuantity: 1, purchaseCount: 13, lastPurchasedAt: now.subtract(const Duration(days: 6))),
      Product(id: 'prod_pois', householdId: householdId, name: 'Petits pois surgelés', defaultCategoryId: 'cat_frozen', defaultUnit: 'sachet', defaultQuantity: 1, purchaseCount: 8, lastPurchasedAt: now.subtract(const Duration(days: 9))),
      Product(id: 'prod_dentifrice', householdId: householdId, name: 'Dentifrice', defaultCategoryId: 'cat_hygiene', defaultUnit: 'pièce', defaultQuantity: 1, purchaseCount: 5, lastPurchasedAt: now.subtract(const Duration(days: 25))),
      Product(id: 'prod_lessive', householdId: householdId, name: 'Lessive liquide', defaultCategoryId: 'cat_home', defaultUnit: 'L', defaultQuantity: 1.5, purchaseCount: 4, lastPurchasedAt: now.subtract(const Duration(days: 28))),
      Product(id: 'prod_sopalin', householdId: householdId, name: 'Essuie-tout', defaultCategoryId: 'cat_home', defaultUnit: 'pack', defaultQuantity: 1, purchaseCount: 9, lastPurchasedAt: now.subtract(const Duration(days: 13))),
    ];

    final lists = [
      ShoppingList(
        id: weeklyListId,
        householdId: householdId,
        ownerId: camilleId,
        visibility: ShoppingListVisibility.household,
        name: 'Courses de la semaine',
        status: ShoppingListStatus.active,
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      ShoppingList(
        id: personalListId,
        ownerId: camilleId,
        visibility: ShoppingListVisibility.personal,
        name: 'Brunch dimanche',
        status: ShoppingListStatus.active,
        createdAt: now.subtract(const Duration(hours: 6)),
      ),
      ShoppingList(
        id: archivedListId,
        householdId: householdId,
        ownerId: lucasId,
        visibility: ShoppingListVisibility.household,
        name: 'Dîner samedi dernier',
        status: ShoppingListStatus.archived,
        createdAt: now.subtract(const Duration(days: 8)),
        completedAt: now.subtract(const Duration(days: 7)),
      ),
    ];

    final items = [
      ShoppingListItem(
        id: 'item_1',
        listId: weeklyListId,
        productId: 'prod_bananes',
        name: 'Bananes',
        categoryId: 'cat_produce',
        quantity: 1,
        unit: 'kg',
        note: 'Pas trop mûres',
        addedByUserId: camilleId,
        createdAt: now.subtract(const Duration(hours: 10)),
      ),
      ShoppingListItem(
        id: 'item_2',
        listId: weeklyListId,
        productId: 'prod_avocats',
        name: 'Avocats',
        categoryId: 'cat_produce',
        quantity: 3,
        unit: 'pièce',
        note: 'À manger ce week-end',
        addedByUserId: lucasId,
        createdAt: now.subtract(const Duration(hours: 8)),
      ),
      ShoppingListItem(
        id: 'item_3',
        listId: weeklyListId,
        productId: 'prod_pain',
        name: 'Pain au levain',
        categoryId: 'cat_bakery',
        quantity: 1,
        unit: 'pièce',
        addedByUserId: lucasId,
        createdAt: now.subtract(const Duration(hours: 7)),
      ),
      ShoppingListItem(
        id: 'item_4',
        listId: weeklyListId,
        productId: 'prod_lait',
        name: 'Lait demi-écrémé',
        categoryId: 'cat_fresh',
        quantity: 2,
        unit: 'L',
        addedByUserId: camilleId,
        isChecked: true,
        checkedByUserId: camilleId,
        checkedAt: now.subtract(const Duration(minutes: 25)),
        createdAt: now.subtract(const Duration(hours: 6)),
      ),
      ShoppingListItem(
        id: 'item_5',
        listId: weeklyListId,
        productId: 'prod_oeufs',
        name: 'Œufs bio',
        categoryId: 'cat_fresh',
        quantity: 1,
        unit: 'boîte',
        note: 'Boîte de 12',
        addedByUserId: camilleId,
        createdAt: now.subtract(const Duration(hours: 5)),
      ),
      ShoppingListItem(
        id: 'item_6',
        listId: weeklyListId,
        productId: 'prod_poulet',
        name: 'Filets de poulet',
        categoryId: 'cat_meat',
        quantity: 500,
        unit: 'g',
        addedByUserId: lucasId,
        createdAt: now.subtract(const Duration(hours: 4)),
      ),
      ShoppingListItem(
        id: 'item_7',
        listId: weeklyListId,
        productId: 'prod_pates',
        name: 'Pâtes complètes',
        categoryId: 'cat_pantry',
        quantity: 2,
        unit: 'sachet',
        addedByUserId: camilleId,
        isChecked: true,
        checkedByUserId: lucasId,
        checkedAt: now.subtract(const Duration(minutes: 10)),
        createdAt: now.subtract(const Duration(hours: 4)),
      ),
      ShoppingListItem(
        id: 'item_8',
        listId: weeklyListId,
        productId: 'prod_eau',
        name: 'Eau pétillante',
        categoryId: 'cat_drinks',
        quantity: 1,
        unit: 'pack',
        addedByUserId: lucasId,
        createdAt: now.subtract(const Duration(hours: 3)),
      ),
      ShoppingListItem(
        id: 'item_9',
        listId: weeklyListId,
        productId: 'prod_sopalin',
        name: 'Essuie-tout',
        categoryId: 'cat_home',
        quantity: 1,
        unit: 'pack',
        addedByUserId: camilleId,
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      // Liste personnelle
      ShoppingListItem(
        id: 'item_10',
        listId: personalListId,
        productId: 'prod_jus',
        name: 'Jus d’orange',
        categoryId: 'cat_drinks',
        quantity: 2,
        unit: 'L',
        note: 'Frais pressé',
        addedByUserId: camilleId,
        createdAt: now.subtract(const Duration(hours: 3)),
      ),
      ShoppingListItem(
        id: 'item_11',
        listId: personalListId,
        productId: 'prod_avocats',
        name: 'Avocats',
        categoryId: 'cat_produce',
        quantity: 2,
        unit: 'pièce',
        addedByUserId: camilleId,
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      // Liste archivée
      ShoppingListItem(
        id: 'item_12',
        listId: archivedListId,
        productId: 'prod_saumon',
        name: 'Pavés de saumon',
        categoryId: 'cat_meat',
        quantity: 2,
        unit: 'pièce',
        addedByUserId: lucasId,
        isChecked: true,
        checkedByUserId: lucasId,
        checkedAt: now.subtract(const Duration(days: 7)),
        createdAt: now.subtract(const Duration(days: 8)),
      ),
    ];

    return AppSnapshot(
      currentUserId: camilleId,
      users: users,
      household: household,
      members: members,
      categories: categories,
      products: products,
      lists: lists,
      items: items,
      activeListId: weeklyListId,
      isDarkMode: false,
    );
  }
}
