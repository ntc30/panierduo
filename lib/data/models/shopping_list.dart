enum ShoppingListStatus { active, archived }

enum ShoppingListVisibility { personal, household }

/// Type de liste : courses du quotidien (groupées par Rayons) ou événement / cadeaux (groupées par Personnes).
enum ShoppingListKind { shopping, event }

extension ShoppingListKindX on ShoppingListKind {
  String get label =>
      this == ShoppingListKind.event ? 'Événement / Cadeaux' : 'Courses';

  String get shortLabel =>
      this == ShoppingListKind.event ? 'Événement' : 'Courses';

  bool get isEvent => this == ShoppingListKind.event;

  static ShoppingListKind fromName(String? value) =>
      value == 'event' ? ShoppingListKind.event : ShoppingListKind.shopping;
}

/// Modèle de liste prêt à l'emploi dans « Nouvelle liste ».
class ShoppingListTemplate {
  const ShoppingListTemplate({
    required this.name,
    required this.kind,
    required this.colorHex,
    required this.emoji,
  });

  final String name;
  final ShoppingListKind kind;
  final String colorHex;
  final String emoji;

  static const List<ShoppingListTemplate> all = [
    ShoppingListTemplate(
      name: 'Courses semaine',
      kind: ShoppingListKind.shopping,
      colorHex: '#10B981',
      emoji: '🛒',
    ),
    ShoppingListTemplate(
      name: 'Noël',
      kind: ShoppingListKind.event,
      colorHex: '#EF4444',
      emoji: '🎄',
    ),
    ShoppingListTemplate(
      name: 'Anniversaire',
      kind: ShoppingListKind.event,
      colorHex: '#EC4899',
      emoji: '🎂',
    ),
    ShoppingListTemplate(
      name: 'Cadeaux',
      kind: ShoppingListKind.event,
      colorHex: '#8B5CF6',
      emoji: '🎁',
    ),
    ShoppingListTemplate(
      name: 'Soirée / Repas',
      kind: ShoppingListKind.event,
      colorHex: '#F97316',
      emoji: '🎉',
    ),
    ShoppingListTemplate(
      name: 'Barbecue',
      kind: ShoppingListKind.event,
      colorHex: '#F59E0B',
      emoji: '🔥',
    ),
    ShoppingListTemplate(
      name: 'Vacances',
      kind: ShoppingListKind.event,
      colorHex: '#06B6D4',
      emoji: '✈️',
    ),
    ShoppingListTemplate(
      name: 'Rentrée scolaire',
      kind: ShoppingListKind.event,
      colorHex: '#3B82F6',
      emoji: '🎒',
    ),
  ];
}

enum ListRecurrence { none, daily, weekly, biweekly, monthly }

extension ListRecurrenceX on ListRecurrence {
  String get label {
    switch (this) {
      case ListRecurrence.none:
        return 'Aucune';
      case ListRecurrence.daily:
        return 'Quotidienne';
      case ListRecurrence.weekly:
        return 'Hebdomadaire';
      case ListRecurrence.biweekly:
        return 'Toutes les 2 sem.';
      case ListRecurrence.monthly:
        return 'Mensuelle';
    }
  }

  String get shortLabel {
    switch (this) {
      case ListRecurrence.none:
        return '';
      case ListRecurrence.daily:
        return 'Chaque jour';
      case ListRecurrence.weekly:
        return 'Chaque semaine';
      case ListRecurrence.biweekly:
        return '2 sem.';
      case ListRecurrence.monthly:
        return 'Chaque mois';
    }
  }

  DateTime? nextDateFrom(DateTime base) {
    final clean = DateTime(base.year, base.month, base.day);
    switch (this) {
      case ListRecurrence.none:
        return null;
      case ListRecurrence.daily:
        return clean.add(const Duration(days: 1));
      case ListRecurrence.weekly:
        return clean.add(const Duration(days: 7));
      case ListRecurrence.biweekly:
        return clean.add(const Duration(days: 14));
      case ListRecurrence.monthly:
        return DateTime(clean.year, clean.month + 1, clean.day);
    }
  }
}

class ShoppingList {
  const ShoppingList({
    required this.id,
    this.householdId,
    required this.ownerId,
    required this.visibility,
    required this.name,
    this.kind = ShoppingListKind.shopping,
    this.status = ShoppingListStatus.active,
    this.scheduledDate,
    this.recurrence = ListRecurrence.none,
    this.colorHex,
    required this.createdAt,
    this.completedAt,
  });

  final String id;
  final String? householdId;
  final String ownerId;
  final ShoppingListVisibility visibility;
  final String name;
  final ShoppingListKind kind;
  final ShoppingListStatus status;
  final DateTime? scheduledDate;
  final ListRecurrence recurrence;
  final String? colorHex;
  final DateTime createdAt;
  final DateTime? completedAt;

  bool get isShared => visibility == ShoppingListVisibility.household;
  bool get isEvent => kind == ShoppingListKind.event;
  bool get isArchived => status == ShoppingListStatus.archived;
  bool get isRecurring => recurrence != ListRecurrence.none;

  static String? formatDateForSql(DateTime? d) {
    if (d == null) return null;
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  ShoppingList copyWith({
    String? name,
    ShoppingListKind? kind,
    ShoppingListStatus? status,
    ShoppingListVisibility? visibility,
    String? householdId,
    DateTime? scheduledDate,
    bool clearScheduledDate = false,
    ListRecurrence? recurrence,
    String? colorHex,
    bool clearColorHex = false,
    DateTime? completedAt,
    bool clearCompletedAt = false,
  }) {
    return ShoppingList(
      id: id,
      householdId: householdId ?? this.householdId,
      ownerId: ownerId,
      visibility: visibility ?? this.visibility,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      status: status ?? this.status,
      scheduledDate:
          clearScheduledDate ? null : (scheduledDate ?? this.scheduledDate),
      recurrence: recurrence ?? this.recurrence,
      colorHex: clearColorHex ? null : (colorHex ?? this.colorHex),
      createdAt: createdAt,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'household_id': householdId,
        'owner_id': ownerId,
        'visibility': visibility.name,
        'name': name,
        'kind': kind.name,
        'status': status.name,
        'scheduled_date': formatDateForSql(scheduledDate),
        'recurrence': recurrence.name,
        'color_hex': colorHex,
        'created_at': createdAt.toIso8601String(),
        'completed_at': completedAt?.toIso8601String(),
      };

  factory ShoppingList.fromJson(Map<String, dynamic> json) => ShoppingList(
        id: json['id'] as String,
        householdId: json['household_id'] as String?,
        ownerId: json['owner_id'] as String? ?? 'user_camille',
        visibility: (json['visibility'] as String?) == 'personal'
            ? ShoppingListVisibility.personal
            : ShoppingListVisibility.household,
        name: json['name'] as String,
        kind: ShoppingListKindX.fromName(json['kind'] as String?),
        status: (json['status'] as String?) == 'archived'
            ? ShoppingListStatus.archived
            : ShoppingListStatus.active,
        scheduledDate: json['scheduled_date'] != null
            ? DateTime.tryParse(json['scheduled_date'] as String)
            : null,
        recurrence: ListRecurrence.values.firstWhere(
          (r) => r.name == json['recurrence'],
          orElse: () => ListRecurrence.none,
        ),
        colorHex: json['color_hex'] as String?,
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ?? DateTime.now(),
        completedAt: json['completed_at'] != null
            ? DateTime.tryParse(json['completed_at'] as String)
            : null,
      );
}
