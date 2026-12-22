class HouseholdNotification {
  const HouseholdNotification({
    required this.id,
    required this.householdId,
    this.actorUserId,
    required this.type,
    required this.title,
    this.body,
    this.listId,
    this.readBy = const [],
    required this.createdAt,
  });

  final String id;
  final String householdId;
  final String? actorUserId;
  final String type; // item_added | approval_needed | item_approved | item_rejected | list_completed
  final String title;
  final String? body;
  final String? listId;
  final List<String> readBy;
  final DateTime createdAt;

  bool isReadBy(String userId) => readBy.contains(userId);

  HouseholdNotification copyWith({List<String>? readBy}) => HouseholdNotification(
        id: id,
        householdId: householdId,
        actorUserId: actorUserId,
        type: type,
        title: title,
        body: body,
        listId: listId,
        readBy: readBy ?? this.readBy,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'household_id': householdId,
        'actor_user_id': actorUserId,
        'type': type,
        'title': title,
        'body': body,
        'list_id': listId,
        'read_by': readBy,
        'created_at': createdAt.toIso8601String(),
      };

  factory HouseholdNotification.fromJson(Map<String, dynamic> json) =>
      HouseholdNotification(
        id: json['id'] as String,
        householdId: json['household_id'] as String,
        actorUserId: json['actor_user_id'] as String?,
        type: json['type'] as String? ?? 'item_added',
        title: json['title'] as String? ?? '',
        body: json['body'] as String?,
        listId: json['list_id'] as String?,
        readBy: (json['read_by'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
            DateTime.now(),
      );
}
