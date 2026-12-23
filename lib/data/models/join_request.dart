class JoinRequest {
  const JoinRequest({
    required this.id,
    required this.householdId,
    required this.userId,
    required this.requesterName,
    required this.requesterColorHex,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String householdId;
  final String userId;
  final String requesterName;
  final String requesterColorHex;
  final String status; // pending | approved | rejected
  final DateTime createdAt;

  bool get isPending => status == 'pending';

  Map<String, dynamic> toJson() => {
        'id': id,
        'household_id': householdId,
        'user_id': userId,
        'requester_name': requesterName,
        'requester_color': requesterColorHex,
        'status': status,
        'created_at': createdAt.toIso8601String(),
      };

  factory JoinRequest.fromJson(Map<String, dynamic> json) => JoinRequest(
        id: json['id'] as String,
        householdId: json['household_id'] as String,
        userId: json['user_id'] as String,
        requesterName: json['requester_name'] as String? ?? 'Membre',
        requesterColorHex: json['requester_color'] as String? ?? '#38BDF8',
        status: json['status'] as String? ?? 'pending',
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
            DateTime.now(),
      );
}
