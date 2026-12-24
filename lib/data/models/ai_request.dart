import 'dart:convert';

enum AiRequestType {
  mealPlan('meal_plan', 'Idée repas / menu', '🍽️'),
  bulkText('bulk_text', 'Ajout texte / dictée', '📝'),
  receiptScan('receipt_scan', 'Scan ticket / photo', '📸'),
  enrichIcons('enrich_icons', 'Enrichir les icônes', '✨');

  const AiRequestType(this.dbValue, this.label, this.emoji);

  final String dbValue;
  final String label;
  final String emoji;

  static AiRequestType fromDb(String? value) {
    for (final t in AiRequestType.values) {
      if (t.dbValue == value || t.name == value) return t;
    }
    return AiRequestType.bulkText;
  }
}

enum AiRequestStatus {
  pending('pending', 'En attente de traitement'),
  completed('completed', 'Traitée ✓'),
  rejected('rejected', 'Refusée');

  const AiRequestStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static AiRequestStatus fromDb(String? value) {
    for (final s in AiRequestStatus.values) {
      if (s.dbValue == value || s.name == value) return s;
    }
    return AiRequestStatus.pending;
  }
}

class AiRequest {
  const AiRequest({
    required this.id,
    required this.householdId,
    this.listId,
    required this.requesterUserId,
    required this.requesterName,
    required this.requestType,
    required this.inputText,
    this.photoUrl,
    required this.aiPrompt,
    this.status = AiRequestStatus.pending,
    this.resultJson,
    this.adminNote,
    this.appliedCount = 0,
    required this.createdAt,
    this.completedAt,
  });

  final String id;
  final String householdId;
  final String? listId;
  final String requesterUserId;
  final String requesterName;
  final AiRequestType requestType;
  final String inputText;
  final String? photoUrl;
  final String aiPrompt;
  final AiRequestStatus status;
  final dynamic resultJson;
  final String? adminNote;
  final int appliedCount;
  final DateTime createdAt;
  final DateTime? completedAt;

  bool get isPending => status == AiRequestStatus.pending;
  bool get isCompleted => status == AiRequestStatus.completed;
  bool get isRejected => status == AiRequestStatus.rejected;

  /// Articles extraits du JSON de résultat (pour tickets scannés / aperçus).
  List<Map<String, dynamic>> get resultItems {
    final res = resultJson;
    if (res is List) {
      return res
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (res is Map && res['items'] is List) {
      return (res['items'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return const [];
  }

  /// Nom du magasin dominant détecté dans le résultat JSON d'un ticket.
  String? get detectedStoreName => detectStoreNameFromJson(resultJson);

  /// Total estimé en euros (somme des prix unitaires × quantité ou prix ligne).
  double? get estimatedTotalPrice => estimateTotalFromJson(resultJson);

  /// Détecte le nom du magasin principal dans un JSON renvoyé par l'IA.
  static String? detectStoreNameFromJson(dynamic json) {
    if (json == null) return null;
    if (json is Map) {
      final topStore = (json['store'] ?? '').toString().trim();
      if (topStore.isNotEmpty) return topStore;
    }
    final items = json is List
        ? json.whereType<Map>()
        : (json is Map && json['items'] is List
            ? (json['items'] as List).whereType<Map>()
            : const <Map>[]);
    final counts = <String, ({String label, int count})>{};
    for (final raw in items) {
      final store = (raw['store'] ?? '').toString().trim();
      if (store.isEmpty) continue;
      final key = store.toLowerCase();
      final prev = counts[key];
      counts[key] = (
        label: prev?.label ?? store,
        count: (prev?.count ?? 0) + 1,
      );
    }
    if (counts.isEmpty) {
      if (json is Map) {
        final listName = (json['list_name'] ?? '').toString().trim();
        if (listName.isNotEmpty) return listName;
      }
      return null;
    }
    final sorted = counts.values.toList()
      ..sort((a, b) => b.count.compareTo(a.count));
    return sorted.first.label;
  }

  /// Calcule le total estimé d'un résultat JSON de ticket (en euros).
  static double? estimateTotalFromJson(dynamic json) {
    final items = json is List
        ? json.whereType<Map>()
        : (json is Map && json['items'] is List
            ? (json['items'] as List).whereType<Map>()
            : const <Map>[]);
    var sum = 0.0;
    var hasAny = false;
    for (final raw in items) {
      final rawPrice = raw['price'] ?? raw['unit_price'];
      if (rawPrice == null) continue;
      final price = double.tryParse(
        rawPrice.toString().replaceAll('€', '').replaceAll(',', '.').trim(),
      );
      if (price == null || price <= 0) continue;
      sum += price;
      hasAny = true;
    }
    return hasAny ? double.parse(sum.toStringAsFixed(2)) : null;
  }

  /// Suggère un nom de liste clair pour un ou plusieurs tickets scannés.
  static String suggestReceiptListName(List<AiRequest> scans) {
    if (scans.isEmpty) return 'Courses tickets';
    if (scans.length == 1) {
      final s = scans.first;
      final store = s.detectedStoreName;
      if (store != null && store.isNotEmpty) return store;
      final dd = s.createdAt.day.toString().padLeft(2, '0');
      final mm = s.createdAt.month.toString().padLeft(2, '0');
      return 'Ticket du $dd/$mm';
    }
    final stores = <String>[];
    final seen = <String>{};
    for (final s in scans) {
      final store = s.detectedStoreName;
      if (store != null && store.isNotEmpty && seen.add(store.toLowerCase())) {
        stores.add(store);
      }
    }
    if (stores.isNotEmpty && stores.length <= 3) {
      return stores.join(' + ');
    }
    return 'Courses (${scans.length} tickets)';
  }

  AiRequest copyWith({
    AiRequestStatus? status,
    dynamic resultJson,
    String? adminNote,
    int? appliedCount,
    DateTime? completedAt,
  }) {
    return AiRequest(
      id: id,
      householdId: householdId,
      listId: listId,
      requesterUserId: requesterUserId,
      requesterName: requesterName,
      requestType: requestType,
      inputText: inputText,
      photoUrl: photoUrl,
      aiPrompt: aiPrompt,
      status: status ?? this.status,
      resultJson: resultJson ?? this.resultJson,
      adminNote: adminNote ?? this.adminNote,
      appliedCount: appliedCount ?? this.appliedCount,
      createdAt: createdAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'household_id': householdId,
        'list_id': listId,
        'requester_user_id': requesterUserId,
        'requester_name': requesterName,
        'request_type': requestType.dbValue,
        'input_text': inputText,
        'photo_url': photoUrl,
        'ai_prompt': aiPrompt,
        'status': status.dbValue,
        'result_json': resultJson,
        'admin_note': adminNote,
        'applied_count': appliedCount,
        'created_at': createdAt.toIso8601String(),
        'completed_at': completedAt?.toIso8601String(),
      };

  factory AiRequest.fromJson(Map<String, dynamic> json) {
    dynamic parsedResult = json['result_json'];
    if (parsedResult is String && parsedResult.trim().isNotEmpty) {
      try {
        parsedResult = jsonDecode(parsedResult);
      } catch (_) {}
    }
    return AiRequest(
      id: json['id'] as String,
      householdId: json['household_id'] as String,
      listId: json['list_id'] as String?,
      requesterUserId: json['requester_user_id'] as String,
      requesterName: json['requester_name'] as String? ?? 'Membre',
      requestType: AiRequestType.fromDb(json['request_type'] as String?),
      inputText: json['input_text'] as String? ?? '',
      photoUrl: json['photo_url'] as String?,
      aiPrompt: json['ai_prompt'] as String? ?? '',
      status: AiRequestStatus.fromDb(json['status'] as String?),
      resultJson: parsedResult,
      adminNote: json['admin_note'] as String?,
      appliedCount: (json['applied_count'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
      completedAt: json['completed_at'] != null
          ? DateTime.tryParse(json['completed_at'] as String)
          : null,
    );
  }
}
