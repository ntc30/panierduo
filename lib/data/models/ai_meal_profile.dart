import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Préférences repas du foyer utilisées par l'onglet IA pour adapter
/// automatiquement les réponses rapides et le prompt complet.
class AiMealProfile {
  const AiMealProfile({
    this.adults = 2,
    this.children = 0,
    this.preferences = const [],
    this.allergies = const [],
    this.likesAndDislikes = '',
  });

  final int adults;
  final int children;
  final List<String> preferences;
  final List<String> allergies;
  final String likesAndDislikes;

  static const List<String> availablePreferences = [
    'Familial',
    'Rapide (20 min)',
    'Équilibré',
    'Gourmand',
    'Petit budget',
    'Végétarien',
    'Végan',
    'Italien',
    'Méditerranéen',
    'Asiatique',
    'Batch cooking',
    'Sans porc',
    'Halal',
  ];

  static const List<String> availableAllergies = [
    'Gluten',
    'Lactose',
    'Arachides',
    'Fruits à coque',
    'Œufs',
    'Poisson',
    'Crustacés',
    'Soja',
    'Sésame',
  ];

  int get totalPeople => (adults + children).clamp(1, 30);

  String get peopleLabel {
    final total = totalPeople;
    if (children <= 0) {
      return '$total personne${total > 1 ? 's' : ''}';
    }
    return '$total personnes ($adults adulte${adults > 1 ? 's' : ''} et $children enfant${children > 1 ? 's' : ''})';
  }

  String get shortPeopleLabel {
    if (children <= 0) return '$totalPeople pers.';
    return '$totalPeople pers. ($adults ad. + $children enf.)';
  }

  String get summaryLabel {
    final parts = <String>[shortPeopleLabel];
    if (preferences.isNotEmpty) {
      parts.add(preferences.take(2).join(', ') +
          (preferences.length > 2 ? ' +${preferences.length - 2}' : ''));
    }
    if (allergies.isNotEmpty) {
      parts.add('Sans ${allergies.take(2).join(', ').toLowerCase()}'
          '${allergies.length > 2 ? ' +${allergies.length - 2}' : ''}');
    }
    return parts.join(' • ');
  }

  /// Texte concis injecté dans les chips de requêtes rapides.
  String buildConstraintSentence() {
    final parts = <String>[];
    if (allergies.isNotEmpty) {
      parts.add('IMPORTANT : sans ${allergies.map((a) => a.toLowerCase()).join(', ')}.');
    }
    if (likesAndDislikes.trim().isNotEmpty) {
      parts.add('Goûts / à éviter : ${likesAndDislikes.trim()}.');
    }
    return parts.join(' ');
  }

  /// Bloc détaillé injecté dans le prompt IA complet copié par l'admin.
  String toPromptContextBlock() {
    final buf = StringBuffer()
      ..writeln('PROFIL FOYER, PRÉFÉRENCES & ALLERGIES')
      ..writeln('- Convives : $peopleLabel');
    if (preferences.isNotEmpty) {
      buf.writeln('- Style / préférences : ${preferences.join(', ')}');
    }
    if (allergies.isNotEmpty) {
      buf.writeln(
        '- ALLERGIES / INTOLÉRANCES (impératif, remplacer tout ingrédient concerné) : ${allergies.join(', ')}',
      );
    }
    if (likesAndDislikes.trim().isNotEmpty) {
      buf.writeln('- Goûts / à éviter : ${likesAndDislikes.trim()}');
    }
    return buf.toString().trimRight();
  }

  AiMealProfile copyWith({
    int? adults,
    int? children,
    List<String>? preferences,
    List<String>? allergies,
    String? likesAndDislikes,
  }) {
    return AiMealProfile(
      adults: (adults ?? this.adults).clamp(1, 12),
      children: (children ?? this.children).clamp(0, 10),
      preferences: preferences ?? this.preferences,
      allergies: allergies ?? this.allergies,
      likesAndDislikes: likesAndDislikes ?? this.likesAndDislikes,
    );
  }

  Map<String, dynamic> toJson() => {
        'adults': adults,
        'children': children,
        'preferences': preferences,
        'allergies': allergies,
        'likes_and_dislikes': likesAndDislikes,
      };

  factory AiMealProfile.fromJson(Map<String, dynamic> json) => AiMealProfile(
        adults: ((json['adults'] as num?)?.toInt() ?? 2).clamp(1, 12),
        children: ((json['children'] as num?)?.toInt() ?? 0).clamp(0, 10),
        preferences: (json['preferences'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        allergies: (json['allergies'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        likesAndDislikes: (json['likes_and_dislikes'] as String?) ?? '',
      );

  static String _prefsKey(String householdId) =>
      'smartpanier_ai_meal_profile_${householdId.isEmpty ? 'default' : householdId}';

  static Future<AiMealProfile> load(String householdId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey(householdId));
      if (raw == null || raw.isEmpty) return const AiMealProfile();
      return AiMealProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AiMealProfile();
    }
  }

  static Future<void> save(String householdId, AiMealProfile profile) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey(householdId), jsonEncode(profile.toJson()));
    } catch (_) {}
  }
}
