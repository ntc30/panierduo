import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/feature_flags.dart';
import '../../core/platform/ai_prompt_builder.dart';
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
import '../seed/initial_seed.dart';

/// Configuration injectée via `--dart-define-from-file=supabase_config.json`
/// ou `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`.
class SupabaseConfig {
  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const String mobileRedirectUri = 'io.panierduo.app://login-callback';

  static bool get isConfigured =>
      url.isNotEmpty &&
      anonKey.isNotEmpty &&
      !url.contains('VOTRE-PROJET') &&
      !anonKey.contains('VOTRE_CLE');

  static bool isInitialized = false;

  static Future<void> tryInitialize() async {
    if (!isConfigured || isInitialized) return;
    try {
      await Supabase.initialize(
        url: url,
        publishableKey: anonKey,
        authOptions: const FlutterAuthClientOptions(
          authFlowType: AuthFlowType.pkce,
        ),
      );
      isInitialized = true;
    } catch (e) {
      debugPrint('Supabase init failed, falling back to local mode: $e');
      isInitialized = false;
    }
  }

  static SupabaseClient? get clientOrNull =>
      isInitialized ? Supabase.instance.client : null;
}

/// Service cloud temps réel : PostgreSQL + RLS + Supabase Realtime.
/// Toutes les opérations échouent silencieusement vers le cache local en cas de
/// perte réseau (supermarché sans 4G/5G).
class SupabaseSyncService {
  SupabaseSyncService(this._client);

  final SupabaseClient _client;
  RealtimeChannel? _channel;
  String? _subscribedHouseholdId;

  User? get currentAuthUser => _client.auth.currentUser;

  /// Garantit qu'une ligne `public.users` existe pour l'utilisateur connecté.
  Future<void> ensureProfile({
    String? preferredName,
    String? preferredColor,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) return;

    final existing = await _client
        .from('users')
        .select('id')
        .eq('id', user.id)
        .maybeSingle();

    if (existing == null) {
      final meta = user.userMetadata ?? const {};
      final name = (preferredName ??
              meta['display_name'] ??
              meta['full_name'] ??
              meta['name'] ??
              user.email?.split('@').first ??
              'Membre')
          .toString()
          .trim();
      final color = (preferredColor ?? meta['color'] ?? '#10B981').toString();

      await _client.from('users').insert({
        'id': user.id,
        'display_name': name.isEmpty ? 'Membre' : name,
        'avatar_url': meta['avatar_url'],
        'color': color,
      });
    }
  }

  /// Retourne l'ID du foyer actif de l'utilisateur, ou null s'il n'en a pas encore.
  Future<String?> fetchUserHouseholdId() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    final row = await _client
        .from('household_members')
        .select('household_id')
        .eq('user_id', user.id)
        .order('joined_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return row?['household_id'] as String?;
  }

  /// Crée un foyer et une première liste partagée par défaut pour un nouvel inscrit.
  Future<String> createHouseholdWithStarterList(String name) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Non authentifié.');

    await ensureProfile();

    final hh = await _client
        .from('households')
        .insert({
          'name': name.trim().isEmpty ? 'Mon foyer' : name.trim(),
          'owner_id': user.id,
        })
        .select()
        .single();
    final hhId = hh['id'] as String;

    await _client.from('household_members').insert({
      'household_id': hhId,
      'user_id': user.id,
      'role': 'owner',
    });

    // Crée une première liste partagée prête à l'emploi
    await _client.from('shopping_lists').insert({
      'household_id': hhId,
      'owner_id': user.id,
      'visibility': 'household',
      'name': 'Courses de la semaine',
      'status': 'active',
    });

    return hhId;
  }

  /// Envoie une demande d'adhésion à un foyer par son code (en attente de validation).
  Future<String> requestJoinHouseholdByCode(String code) async {
    await ensureProfile();
    final result = await _client.rpc(
      'request_join_household_by_code',
      params: {'p_code': code.trim().toUpperCase()},
    );
    return result.toString();
  }

  /// Accepte une demande d'adhésion (profil Adulte ou Enfant).
  Future<void> approveJoinRequest(
    String requestId, {
    HouseholdRole role = HouseholdRole.member,
  }) async {
    await _client.rpc(
      'approve_join_request',
      params: {'p_request_id': requestId, 'p_role': role.name},
    );
  }

  /// Refuse une demande d'adhésion.
  Future<void> rejectJoinRequest(String requestId) async {
    await _client.rpc(
      'reject_join_request',
      params: {'p_request_id': requestId},
    );
  }

  /// Charge les demandes en attente du foyer (visible par le propriétaire).
  Future<List<JoinRequest>> _loadPendingJoinRequests(String hhId) async {
    try {
      final rows = await _client
          .from('household_join_requests')
          .select()
          .eq('household_id', hhId)
          .eq('status', 'pending')
          .order('created_at', ascending: false);
      return rows.map<JoinRequest>((r) => JoinRequest.fromJson(r)).toList();
    } catch (_) {
      return const [];
    }
  }

  /// Charge un snapshot complet synchronisé depuis PostgreSQL.
  Future<AppSnapshot?> loadSnapshot({
    required bool isDarkMode,
    String? preferredActiveListId,
  }) async {
    final authUser = _client.auth.currentUser;
    if (authUser == null) return null;

    await ensureProfile();

    var hhId = await fetchUserHouseholdId();
    if (hhId == null) {
      // Premier login Google/email sans foyer -> création automatique d'un espace prêt
      return null;
    }

    final hhRow = await _client
        .from('households')
        .select()
        .eq('id', hhId)
        .single();

    final memberRows = await _client
        .from('household_members')
        .select()
        .eq('household_id', hhId);

    final memberIds = memberRows
        .map<String>((m) => m['user_id'] as String)
        .toList();

    final userRows = memberIds.isEmpty
        ? <Map<String, dynamic>>[]
        : await _client.from('users').select().inFilter('id', memberIds);

    final catRows = await _client
        .from('categories')
        .select()
        .or('household_id.is.null,household_id.eq.$hhId')
        .order('sort_order');

    final orderRows = await _client
        .from('household_category_orders')
        .select()
        .eq('household_id', hhId);
    final customOrderMap = <String, Map<String, dynamic>>{
      for (final o in orderRows) o['category_id'] as String: o,
    };

    final productRows = await _client
        .from('products')
        .select()
        .eq('household_id', hhId)
        .order('purchase_count', ascending: false);

    final listRows = await _client
        .from('shopping_lists')
        .select()
        .or('owner_id.eq.${authUser.id},household_id.eq.$hhId')
        .order('created_at', ascending: false);

    final listIds = listRows.map<String>((l) => l['id'] as String).toList();
    final itemRows = listIds.isEmpty
        ? <Map<String, dynamic>>[]
        : await _client
            .from('shopping_list_items')
            .select()
            .inFilter('list_id', listIds)
            .order('created_at');

    final users = userRows
        .map<AppUser>(
          (u) => AppUser(
            id: u['id'] as String,
            displayName: u['display_name'] as String? ?? 'Membre',
            email: u['id'] == authUser.id ? authUser.email : null,
            avatarUrl: u['avatar_url'] as String?,
            colorHex: u['color'] as String? ?? '#10B981',
            subscriptionTier: (u['subscription_tier'] as String?) == 'pro'
                ? PlanTier.pro
                : PlanTier.free,
            createdAt: DateTime.tryParse(u['created_at'] as String? ?? '') ??
                DateTime.now(),
          ),
        )
        .toList();

    final household = Household.fromJson(hhRow);
    final members = memberRows
        .map<HouseholdMember>((m) => HouseholdMember.fromJson(m))
        .toList();

    final categories = catRows
        .where((c) {
          final override = customOrderMap[c['id'] as String];
          return override?['is_hidden'] != true;
        })
        .map<ShoppingCategory>((c) {
          final id = c['id'] as String;
          final override = customOrderMap[id];
          final base = ShoppingCategory.fromJson(c);
          return base.copyWith(
            name: override?['custom_name'] as String? ?? base.name,
            iconName: override?['custom_icon'] as String? ?? base.iconName,
            colorHex:
                override?['custom_color_hex'] as String? ?? base.colorHex,
            kind: CategoryKind.fromName(
              (override?['custom_kind'] as String?) ??
                  (c['kind'] as String?),
            ),
            sortOrder: (override?['sort_order'] as num?)?.toInt() ??
                (c['sort_order'] as num?)?.toInt() ??
                0,
          );
        })
        .toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    final fallbackCatId = categories.isNotEmpty ? categories.first.id : 'cat_pantry';

    final products = productRows.map<Product>((p) {
      return Product(
        id: p['id'] as String,
        householdId: p['household_id'] as String,
        name: p['name'] as String,
        defaultCategoryId: (p['default_category_id'] as String?) ?? fallbackCatId,
        defaultUnit: p['default_unit'] as String? ?? 'pièce',
        defaultQuantity: (p['default_quantity'] as num?)?.toDouble() ?? 1,
        brand: p['brand'] as String?,
        defaultPrice: (p['default_price'] as num?)?.toDouble(),
        defaultStore: p['default_store'] as String?,
        photoUrl: p['photo_url'] as String?,
        iconEmoji: p['icon_emoji'] as String?,
        isFavorite: p['is_favorite'] as bool? ?? false,
        purchaseCount: (p['purchase_count'] as num?)?.toInt() ?? 0,
        lastPurchasedAt: p['last_purchased_at'] != null
            ? DateTime.tryParse(p['last_purchased_at'] as String)
            : null,
      );
    }).toList();

    final lists = listRows
        .map<ShoppingList>((l) => ShoppingList.fromJson(l))
        .toList();

    final items = itemRows.map<ShoppingListItem>((i) {
      return ShoppingListItem(
        id: i['id'] as String,
        listId: i['list_id'] as String,
        productId: i['product_id'] as String?,
        name: i['name'] as String,
        categoryId: (i['category_id'] as String?) ?? fallbackCatId,
        quantity: (i['quantity'] as num?)?.toDouble() ?? 1,
        unit: i['unit'] as String? ?? 'pièce',
        brand: i['brand'] as String?,
        unitPrice: (i['unit_price'] as num?)?.toDouble(),
        store: i['store'] as String?,
        photoUrl: i['photo_url'] as String?,
        iconEmoji: i['icon_emoji'] as String?,
        note: i['note'] as String?,
        addedByUserId: i['added_by_user_id'] as String,
        isChecked: i['is_checked'] as bool? ?? false,
        checkedByUserId: i['checked_by_user_id'] as String?,
        checkedAt: i['checked_at'] != null
            ? DateTime.tryParse(i['checked_at'] as String)
            : null,
        createdAt: DateTime.tryParse(i['created_at'] as String? ?? '') ??
            DateTime.now(),
        approvalStatus: ItemApprovalStatus.values.firstWhere(
          (s) => s.name == i['approval_status'],
          orElse: () => ItemApprovalStatus.approved,
        ),
        approvedByUserId: i['approved_by_user_id'] as String?,
        approvedAt: i['approved_at'] != null
            ? DateTime.tryParse(i['approved_at'] as String)
            : null,
        needsVote: i['needs_vote'] as bool? ?? false,
        voteTargetUserId: i['vote_target_user_id'] as String?,
        votes: ShoppingListItem.parseVotes(i['votes']),
      );
    }).toList();

    final notifRows = await _client
        .from('household_notifications')
        .select()
        .eq('household_id', hhId)
        .order('created_at', ascending: false)
        .limit(40);
    final notifications = notifRows
        .map<HouseholdNotification>((n) => HouseholdNotification.fromJson(n))
        .toList();

    final pendingJoinRequests = household.ownerId == authUser.id
        ? await _loadPendingJoinRequests(hhId)
        : const <JoinRequest>[];

    final isAdmin =
        (authUser.email ?? '').toLowerCase() == kSmartPanierAdminEmail;
    final aiRequests = await _loadAiRequests(hhId, isAdmin: isAdmin);
    final recipes = await _loadRecipes(hhId);

    var activeListId = preferredActiveListId ?? '';
    if (!lists.any((l) => l.id == activeListId)) {
      activeListId = lists.isNotEmpty ? lists.first.id : '';
    }

    return AppSnapshot(
      currentUserId: authUser.id,
      users: users,
      household: household,
      members: members,
      categories: categories,
      products: products,
      lists: lists,
      items: items,
      notifications: notifications,
      pendingJoinRequests: pendingJoinRequests,
      aiRequests: aiRequests,
      recipes: recipes,
      activeListId: activeListId,
      isDarkMode: isDarkMode,
    );
  }

  Future<List<Recipe>> _loadRecipes(String hhId) async {
    try {
      final rows = await _client
          .from('recipes')
          .select()
          .eq('household_id', hhId)
          .order('created_at', ascending: false)
          .limit(100);
      return rows.map<Recipe>((r) => Recipe.fromJson(r)).toList();
    } catch (e) {
      debugPrint('Supabase _loadRecipes error: $e');
      return const [];
    }
  }

  Future<List<AiRequest>> _loadAiRequests(
    String hhId, {
    required bool isAdmin,
  }) async {
    try {
      final query = _client.from('ai_requests').select();
      final rows = isAdmin
          ? await query.order('created_at', ascending: false).limit(100)
          : await query
              .eq('household_id', hhId)
              .order('created_at', ascending: false)
              .limit(50);
      return rows.map<AiRequest>((r) => AiRequest.fromJson(r)).toList();
    } catch (e) {
      debugPrint('Supabase _loadAiRequests error: $e');
      return const [];
    }
  }

  /// Écoute les changements temps réel du foyer (articles, listes, produits, rayons, membres).
  /// Idempotent : ne détruit jamais le canal s'il écoute déjà ce même foyer.
  void subscribeToChanges(
    String householdId,
    void Function(String table, PostgresChangeEvent event) onChange,
  ) {
    if (_channel != null && _subscribedHouseholdId == householdId) {
      return;
    }
    unsubscribe();
    _subscribedHouseholdId = householdId;
    final channel = _client.channel('smartpanier_$householdId');

    channel
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'shopping_list_items',
        callback: (payload) => onChange('shopping_list_items', payload.eventType),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'shopping_lists',
        callback: (payload) => onChange('shopping_lists', payload.eventType),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'products',
        callback: (payload) => onChange('products', payload.eventType),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'household_category_orders',
        callback: (payload) =>
            onChange('household_category_orders', payload.eventType),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'categories',
        callback: (payload) => onChange('categories', payload.eventType),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'household_notifications',
        callback: (payload) =>
            onChange('household_notifications', payload.eventType),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'household_members',
        callback: (payload) =>
            onChange('household_members', payload.eventType),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'households',
        callback: (payload) => onChange('households', payload.eventType),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'users',
        callback: (payload) => onChange('users', payload.eventType),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'household_join_requests',
        callback: (payload) =>
            onChange('household_join_requests', payload.eventType),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'ai_requests',
        callback: (payload) => onChange('ai_requests', payload.eventType),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'recipes',
        callback: (payload) => onChange('recipes', payload.eventType),
      )
      ..subscribe();

    _channel = channel;
  }

  void unsubscribe() {
    if (_channel != null) {
      unawaited(_client.removeChannel(_channel!));
      _channel = null;
      _subscribedHouseholdId = null;
    }
  }

  // ---- Opérations d'écriture (avec garde-fou silencieux si hors-ligne) ----

  Future<void> upsertProduct(Product product) async {
    final base = {
      'id': product.id,
      'household_id': product.householdId,
      'name': product.name,
      'default_category_id': product.defaultCategoryId,
      'default_unit': product.defaultUnit,
      'default_quantity': product.defaultQuantity,
      'brand': product.brand,
      'default_price': product.defaultPrice,
      'is_favorite': product.isFavorite,
      'purchase_count': product.purchaseCount,
      'last_purchased_at': product.lastPurchasedAt?.toIso8601String(),
    };
    try {
      await _client.from('products').upsert({
        ...base,
        'default_store': product.defaultStore,
        'photo_url': product.photoUrl,
        'icon_emoji': product.iconEmoji,
      });
    } catch (_) {
      try {
        await _client.from('products').upsert(base);
      } catch (e) {
        debugPrint('Supabase upsertProduct error: $e');
      }
    }
  }

  Future<void> deleteProduct(
    String productId, {
    List<String> linkedItemIds = const [],
  }) async {
    try {
      for (final itemId in linkedItemIds) {
        await _client.from('shopping_list_items').delete().eq('id', itemId);
      }
      await _client.from('shopping_list_items').delete().eq('product_id', productId);
    } catch (e) {
      debugPrint('Supabase deleteProduct linked items error: $e');
    }
    try {
      await _client.from('products').delete().eq('id', productId);
    } catch (e) {
      debugPrint('Supabase deleteProduct error: $e');
    }
  }

  Future<void> upsertList(ShoppingList list) async {
    final base = {
      'id': list.id,
      'household_id': list.householdId,
      'owner_id': list.ownerId,
      'visibility': list.visibility.name,
      'name': list.name,
      'status': list.status.name,
      'scheduled_date': ShoppingList.formatDateForSql(list.scheduledDate),
      'recurrence': list.recurrence.name,
      'color_hex': list.colorHex,
      'completed_at': list.completedAt?.toIso8601String(),
    };
    try {
      await _client.from('shopping_lists').upsert({
        ...base,
        'kind': list.kind.name,
      });
    } catch (_) {
      try {
        await _client.from('shopping_lists').upsert(base);
      } catch (e) {
        debugPrint('Supabase upsertList error: $e');
      }
    }
  }

  Future<void> deleteList(String listId) async {
    try {
      await _client.from('shopping_lists').delete().eq('id', listId);
    } catch (e) {
      debugPrint('Supabase deleteList error: $e');
    }
  }

  Future<void> upsertItem(ShoppingListItem item) async {
    final base = {
      'id': item.id,
      'list_id': item.listId,
      'product_id': item.productId,
      'name': item.name,
      'category_id': item.categoryId,
      'quantity': item.quantity,
      'unit': item.unit,
      'brand': item.brand,
      'unit_price': item.unitPrice,
      'note': item.note,
      'added_by_user_id': item.addedByUserId,
      'is_checked': item.isChecked,
      'checked_by_user_id': item.checkedByUserId,
      'checked_at': item.checkedAt?.toIso8601String(),
      'approval_status': item.approvalStatus.name,
      'approved_by_user_id': item.approvedByUserId,
      'approved_at': item.approvedAt?.toIso8601String(),
    };
    try {
      await _client.from('shopping_list_items').upsert({
        ...base,
        'store': item.store,
        'photo_url': item.photoUrl,
        'icon_emoji': item.iconEmoji,
        'needs_vote': item.needsVote,
        'vote_target_user_id': item.voteTargetUserId,
        'votes': item.votes,
      });
    } catch (_) {
      try {
        await _client.from('shopping_list_items').upsert(base);
      } catch (e) {
        debugPrint('Supabase upsertItem error: $e');
      }
    }
  }

  Future<void> insertNotification(HouseholdNotification notif) async {
    try {
      await _client.from('household_notifications').insert({
        'id': notif.id,
        'household_id': notif.householdId,
        'actor_user_id': notif.actorUserId,
        'type': notif.type,
        'title': notif.title,
        'body': notif.body,
        'list_id': notif.listId,
        'read_by': notif.readBy,
      });
      unawaited(
        sendPushToHousehold(
          householdId: notif.householdId,
          actorUserId: notif.actorUserId ?? '',
          title: notif.title,
          body: notif.body,
          listId: notif.listId,
        ),
      );
    } catch (e) {
      debugPrint('Supabase insertNotification error: $e');
    }
  }

  Future<void> markNotificationRead(
    String notifId,
    List<String> readBy,
  ) async {
    try {
      await _client
          .from('household_notifications')
          .update({'read_by': readBy}).eq('id', notifId);
    } catch (e) {
      debugPrint('Supabase markNotificationRead error: $e');
    }
  }

  Future<void> deleteNotification(String notifId) async {
    try {
      await _client.from('household_notifications').delete().eq('id', notifId);
    } catch (e) {
      debugPrint('Supabase deleteNotification error: $e');
    }
  }

  Future<void> clearAllNotifications(String householdId) async {
    try {
      await _client
          .from('household_notifications')
          .delete()
          .eq('household_id', householdId);
    } catch (e) {
      debugPrint('Supabase clearAllNotifications error: $e');
    }
  }

  /// Enregistre un jeton FCM (Android / iOS / Web) pour les notifications push fermées.
  Future<void> upsertPushToken({
    required String householdId,
    required String token,
    required String platform,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null || token.trim().isEmpty) return;
    try {
      await _client.from('device_push_tokens').upsert(
        {
          'user_id': user.id,
          'household_id': householdId,
          'token': token.trim(),
          'platform': platform,
        },
        onConflict: 'token',
      );
    } catch (e) {
      debugPrint('Supabase upsertPushToken error: $e');
    }
  }

  /// Supprime le jeton FCM de cet appareil (évite les conflits multi-comptes à la déconnexion).
  Future<void> deletePushToken(String token) async {
    if (token.trim().isEmpty) return;
    try {
      await _client
          .from('device_push_tokens')
          .delete()
          .eq('token', token.trim());
    } catch (e) {
      debugPrint('Supabase deletePushToken error: $e');
    }
  }

  /// Déclenche l'envoi FCM HTTP v1 aux autres appareils du foyer via Edge Function.
  Future<void> sendPushToHousehold({
    required String householdId,
    required String actorUserId,
    required String title,
    String? body,
    String? listId,
  }) async {
    try {
      await _client.functions.invoke(
        'send-push-notification',
        body: {
          'household_id': householdId,
          'actor_user_id': actorUserId,
          'title': title,
          'body': body ?? '',
          'list_id': listId ?? '',
        },
      );
    } catch (e) {
      debugPrint('Supabase sendPushToHousehold error: $e');
    }
  }

  Future<void> updateMemberRole({
    required String householdId,
    required String userId,
    required HouseholdRole role,
  }) async {
    try {
      await _client
          .from('household_members')
          .update({'role': role.name})
          .eq('household_id', householdId)
          .eq('user_id', userId);
    } catch (e) {
      debugPrint('Supabase updateMemberRole error: $e');
    }
  }

  Future<void> removeMember({
    required String householdId,
    required String userId,
  }) async {
    try {
      await _client
          .from('household_members')
          .delete()
          .eq('household_id', householdId)
          .eq('user_id', userId);
    } catch (e) {
      debugPrint('Supabase removeMember error: $e');
    }
  }

  Future<void> deleteItem(String itemId) async {
    try {
      await _client.from('shopping_list_items').delete().eq('id', itemId);
    } catch (e) {
      debugPrint('Supabase deleteItem error: $e');
    }
  }

  Future<void> saveCategoryOrders(
    String householdId,
    List<ShoppingCategory> sorted,
  ) async {
    try {
      final rows = [
        for (var i = 0; i < sorted.length; i++)
          {
            'household_id': householdId,
            'category_id': sorted[i].id,
            'sort_order': i,
          },
      ];
      await _client.from('household_category_orders').upsert(rows);
    } catch (e) {
      debugPrint('Supabase saveCategoryOrders error: $e');
    }
  }

  Future<void> insertCustomCategory(ShoppingCategory category) async {
    final base = {
      'id': category.id,
      'household_id': category.householdId,
      'name': category.name,
      'icon': category.iconName,
      'color_hex': category.colorHex,
      'sort_order': category.sortOrder,
    };
    try {
      await _client.from('categories').insert({
        ...base,
        'kind': category.kind.name,
      });
    } catch (_) {
      try {
        await _client.from('categories').insert(base);
      } catch (e) {
        debugPrint('Supabase insertCustomCategory error: $e');
      }
    }
  }

  Future<void> updateCategory({
    required String householdId,
    required ShoppingCategory category,
  }) async {
    try {
      if (category.isGlobal) {
        final base = {
          'household_id': householdId,
          'category_id': category.id,
          'sort_order': category.sortOrder,
          'custom_name': category.name,
          'custom_icon': category.iconName,
          'custom_color_hex': category.colorHex,
          'is_hidden': false,
        };
        try {
          await _client.from('household_category_orders').upsert({
            ...base,
            'custom_kind': category.kind.name,
          });
        } catch (_) {
          await _client.from('household_category_orders').upsert(base);
        }
      } else {
        final base = {
          'name': category.name,
          'icon': category.iconName,
          'color_hex': category.colorHex,
        };
        try {
          await _client.from('categories').update({
            ...base,
            'kind': category.kind.name,
          }).eq('id', category.id);
        } catch (_) {
          await _client.from('categories').update(base).eq('id', category.id);
        }
      }
    } catch (e) {
      debugPrint('Supabase updateCategory error: $e');
    }
  }

  Future<void> deleteOrHideCategory({
    required String householdId,
    required ShoppingCategory category,
  }) async {
    try {
      if (category.isGlobal) {
        await _client.from('household_category_orders').upsert({
          'household_id': householdId,
          'category_id': category.id,
          'sort_order': category.sortOrder,
          'is_hidden': true,
        });
      } else {
        await _client.from('categories').delete().eq('id', category.id);
      }
    } catch (e) {
      debugPrint('Supabase deleteOrHideCategory error: $e');
    }
  }

  Future<void> updateUserProfile({
    required String displayName,
    required String colorHex,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) return;
    try {
      await _client.from('users').update({
        'display_name': displayName,
        'color': colorHex,
      }).eq('id', user.id);
    } catch (e) {
      debugPrint('Supabase updateUserProfile error: $e');
    }
  }

  Future<void> updateHousehold(Household household) async {
    try {
      await _client.from('households').update({
        'name': household.name,
        'invite_code': household.inviteCode,
      }).eq('id', household.id);
    } catch (e) {
      debugPrint('Supabase updateHousehold error: $e');
    }
  }

  // ---- Demandes IA (human-in-the-loop) ----

  Future<void> insertAiRequest(AiRequest request) async {
    await _client.from('ai_requests').insert({
      'id': request.id,
      'household_id': request.householdId,
      'list_id': request.listId,
      'requester_user_id': request.requesterUserId,
      'requester_name': request.requesterName,
      'request_type': request.requestType.dbValue,
      'input_text': request.inputText,
      'photo_url': request.photoUrl,
      'ai_prompt': request.aiPrompt,
      'status': request.status.dbValue,
    });
  }

  Future<void> deleteAiRequest(String requestId) async {
    await _client.from('ai_requests').delete().eq('id', requestId);
  }

  Future<int> applyAiRequestResult({
    required String requestId,
    required dynamic resultJson,
    String? adminNote,
  }) async {
    final res = await _client.rpc(
      'apply_ai_request_result',
      params: {
        'p_request_id': requestId,
        'p_result': resultJson,
        'p_admin_note': adminNote,
      },
    );
    return (res as num?)?.toInt() ?? 0;
  }

  Future<void> rejectAiRequest({
    required String requestId,
    String? adminNote,
  }) async {
    await _client.rpc(
      'reject_ai_request',
      params: {
        'p_request_id': requestId,
        'p_admin_note': adminNote,
      },
    );
  }

  Future<void> deleteRecipe(String recipeId) async {
    try {
      await _client.from('recipes').delete().eq('id', recipeId);
    } catch (e) {
      debugPrint('Supabase deleteRecipe error: $e');
    }
  }

  Future<void> updateRecipeFlags({
    required String recipeId,
    required bool isFavorite,
    required bool isDone,
    DateTime? doneAt,
  }) async {
    try {
      await _client.from('recipes').update({
        'is_favorite': isFavorite,
        'is_done': isDone,
        'done_at': doneAt?.toIso8601String(),
      }).eq('id', recipeId);
    } catch (e) {
      debugPrint('Supabase updateRecipeFlags error: $e');
    }
  }

  Future<void> updateRecipePhoto({
    required String recipeId,
    String? photoUrl,
  }) async {
    try {
      await _client.from('recipes').update({
        'photo_url': photoUrl,
      }).eq('id', recipeId);
    } catch (e) {
      debugPrint('Supabase updateRecipePhoto error: $e');
    }
  }
}
