import '../../core/constants/feature_flags.dart';

class AppUser {
  const AppUser({
    required this.id,
    required this.displayName,
    this.email,
    this.avatarUrl,
    required this.colorHex,
    required this.subscriptionTier,
    required this.createdAt,
  });

  final String id;
  final String displayName;
  final String? email;
  final String? avatarUrl;
  final String colorHex;
  final PlanTier subscriptionTier;
  final DateTime createdAt;

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  PlanEntitlements get entitlements => PlanEntitlements.forTier(subscriptionTier);

  AppUser copyWith({
    String? displayName,
    String? email,
    String? avatarUrl,
    String? colorHex,
    PlanTier? subscriptionTier,
  }) {
    return AppUser(
      id: id,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      colorHex: colorHex ?? this.colorHex,
      subscriptionTier: subscriptionTier ?? this.subscriptionTier,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'display_name': displayName,
        'email': email,
        'avatar_url': avatarUrl,
        'color': colorHex,
        'subscription_tier': subscriptionTier.name,
        'created_at': createdAt.toIso8601String(),
      };

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'] as String,
        displayName: json['display_name'] as String,
        email: json['email'] as String?,
        avatarUrl: json['avatar_url'] as String?,
        colorHex: json['color'] as String? ?? '#10B981',
        subscriptionTier: (json['subscription_tier'] as String?) == 'pro'
            ? PlanTier.pro
            : PlanTier.free,
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ?? DateTime.now(),
      );
}
