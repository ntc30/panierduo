enum HouseholdRole { owner, admin, member, child }

extension HouseholdRoleX on HouseholdRole {
  bool get isChild => this == HouseholdRole.child;
  bool get canApproveItems => this != HouseholdRole.child;

  String get label {
    switch (this) {
      case HouseholdRole.owner:
        return 'Parent (propriétaire)';
      case HouseholdRole.admin:
        return 'Parent (admin)';
      case HouseholdRole.member:
        return 'Adulte';
      case HouseholdRole.child:
        return 'Enfant (à valider)';
    }
  }
}

class HouseholdMember {
  const HouseholdMember({
    required this.householdId,
    required this.userId,
    required this.role,
  });

  final String householdId;
  final String userId;
  final HouseholdRole role;

  HouseholdMember copyWith({HouseholdRole? role}) => HouseholdMember(
        householdId: householdId,
        userId: userId,
        role: role ?? this.role,
      );

  Map<String, dynamic> toJson() => {
        'household_id': householdId,
        'user_id': userId,
        'role': role.name,
      };

  factory HouseholdMember.fromJson(Map<String, dynamic> json) => HouseholdMember(
        householdId: json['household_id'] as String,
        userId: json['user_id'] as String,
        role: HouseholdRole.values.firstWhere(
          (r) => r.name == json['role'],
          orElse: () => HouseholdRole.member,
        ),
      );
}

class Household {
  const Household({
    required this.id,
    required this.name,
    required this.inviteCode,
    required this.ownerId,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String inviteCode;
  final String ownerId;
  final DateTime createdAt;

  Household copyWith({String? name, String? inviteCode}) => Household(
        id: id,
        name: name ?? this.name,
        inviteCode: inviteCode ?? this.inviteCode,
        ownerId: ownerId,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'invite_code': inviteCode,
        'owner_id': ownerId,
        'created_at': createdAt.toIso8601String(),
      };

  factory Household.fromJson(Map<String, dynamic> json) => Household(
        id: json['id'] as String,
        name: json['name'] as String,
        inviteCode: json['invite_code'] as String,
        ownerId: json['owner_id'] as String,
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ?? DateTime.now(),
      );
}
