import 'package:flutter/material.dart';

/// Type (sous-groupe) d'une catégorie : Rayons, Personnes ou Événements.
enum CategoryKind {
  aisle('Rayons', 'Rayon', Icons.storefront_rounded),
  person('Personnes', 'Personne', Icons.person_outline_rounded),
  event('Événements', 'Événement', Icons.celebration_rounded);

  const CategoryKind(this.pluralLabel, this.singularLabel, this.icon);

  final String pluralLabel;
  final String singularLabel;
  final IconData icon;

  static CategoryKind fromName(String? value) {
    for (final k in CategoryKind.values) {
      if (k.name == value) return k;
    }
    return CategoryKind.aisle;
  }
}

class CategorySuggestion {
  const CategorySuggestion({
    required this.name,
    required this.kind,
    required this.iconName,
    required this.colorHex,
  });

  final String name;
  final CategoryKind kind;
  final String iconName;
  final String colorHex;
}

class CategoryIconOption {
  const CategoryIconOption(this.name, this.label, this.icon);

  final String name;
  final String label;
  final IconData icon;
}

class ShoppingCategory {
  const ShoppingCategory({
    required this.id,
    this.householdId,
    required this.name,
    required this.iconName,
    required this.colorHex,
    required this.sortOrder,
    this.kind = CategoryKind.aisle,
  });

  final String id;
  final String? householdId; // null = globale
  final String name;
  final String iconName;
  final String colorHex;
  final int sortOrder;
  final CategoryKind kind;

  bool get isGlobal => householdId == null;

  IconData get iconData => iconForName(iconName);

  /// Suggestions prêtes à ajouter en 1 tap selon le groupe.
  static const List<CategorySuggestion> suggestions = [
    // Rayons supplémentaires
    CategorySuggestion(name: 'Bio & Vrac', kind: CategoryKind.aisle, iconName: 'grass', colorHex: '#22C55E'),
    CategorySuggestion(name: 'Cave à vins', kind: CategoryKind.aisle, iconName: 'wine_bar', colorHex: '#8B5CF6'),
    CategorySuggestion(name: 'Bébé', kind: CategoryKind.aisle, iconName: 'child_care', colorHex: '#F472B6'),
    CategorySuggestion(name: 'Animalerie', kind: CategoryKind.aisle, iconName: 'pets', colorHex: '#F59E0B'),
    CategorySuggestion(name: 'Pharmacie', kind: CategoryKind.aisle, iconName: 'medical_services', colorHex: '#EF4444'),
    CategorySuggestion(name: 'Apéro & Snacks', kind: CategoryKind.aisle, iconName: 'fastfood', colorHex: '#F97316'),
    CategorySuggestion(name: 'Cuisine du monde', kind: CategoryKind.aisle, iconName: 'ramen_dining', colorHex: '#FB7185'),
    CategorySuggestion(name: 'Bricolage', kind: CategoryKind.aisle, iconName: 'lightbulb', colorHex: '#EAB308'),
    CategorySuggestion(name: 'Jardin & Fleurs', kind: CategoryKind.aisle, iconName: 'local_florist', colorHex: '#10B981'),
    CategorySuggestion(name: 'Papeterie', kind: CategoryKind.aisle, iconName: 'menu_book', colorHex: '#6366F1'),

    // Personnes (ex: idées cadeaux ou besoins par personne)
    CategorySuggestion(name: 'Maman', kind: CategoryKind.person, iconName: 'favorite', colorHex: '#EC4899'),
    CategorySuggestion(name: 'Papa', kind: CategoryKind.person, iconName: 'person', colorHex: '#3B82F6'),
    CategorySuggestion(name: 'Conjoint(e)', kind: CategoryKind.person, iconName: 'favorite', colorHex: '#F43F5E'),
    CategorySuggestion(name: 'Enfants', kind: CategoryKind.person, iconName: 'child_care', colorHex: '#F59E0B'),
    CategorySuggestion(name: 'Mamie', kind: CategoryKind.person, iconName: 'person', colorHex: '#A78BFA'),
    CategorySuggestion(name: 'Papi', kind: CategoryKind.person, iconName: 'person', colorHex: '#64748B'),
    CategorySuggestion(name: 'Frère / Sœur', kind: CategoryKind.person, iconName: 'groups', colorHex: '#06B6D4'),
    CategorySuggestion(name: 'Ami(e)s', kind: CategoryKind.person, iconName: 'groups', colorHex: '#14B8A6'),
    CategorySuggestion(name: 'Collègues', kind: CategoryKind.person, iconName: 'work', colorHex: '#6366F1'),

    // Événements & cadeaux
    CategorySuggestion(name: 'Noël', kind: CategoryKind.event, iconName: 'park', colorHex: '#EF4444'),
    CategorySuggestion(name: 'Anniversaire', kind: CategoryKind.event, iconName: 'cake', colorHex: '#EC4899'),
    CategorySuggestion(name: 'Cadeaux', kind: CategoryKind.event, iconName: 'card_giftcard', colorHex: '#D946EF'),
    CategorySuggestion(name: 'Fête des mères', kind: CategoryKind.event, iconName: 'local_florist', colorHex: '#F472B6'),
    CategorySuggestion(name: 'Fête des pères', kind: CategoryKind.event, iconName: 'star', colorHex: '#3B82F6'),
    CategorySuggestion(name: 'Mariage', kind: CategoryKind.event, iconName: 'celebration', colorHex: '#EAB308'),
    CategorySuggestion(name: 'Crémaillère', kind: CategoryKind.event, iconName: 'home', colorHex: '#10B981'),
    CategorySuggestion(name: 'Soirée / Apéro', kind: CategoryKind.event, iconName: 'wine_bar', colorHex: '#8B5CF6'),
    CategorySuggestion(name: 'Barbecue', kind: CategoryKind.event, iconName: 'kebab_dining', colorHex: '#F97316'),
    CategorySuggestion(name: 'Vacances', kind: CategoryKind.event, iconName: 'flight', colorHex: '#0EA5E9'),
    CategorySuggestion(name: 'Rentrée scolaire', kind: CategoryKind.event, iconName: 'school', colorHex: '#6366F1'),
    CategorySuggestion(name: 'Pâques', kind: CategoryKind.event, iconName: 'celebration', colorHex: '#F59E0B'),
  ];

  /// Catalogue complet d'icônes disponibles pour les catégories.
  static const List<CategoryIconOption> iconOptions = [
    // Alimentaire & frais
    CategoryIconOption('eco', 'Fruits & Légumes', Icons.eco_rounded),
    CategoryIconOption('grass', 'Bio / Végé', Icons.grass_rounded),
    CategoryIconOption('bakery_dining', 'Boulangerie', Icons.bakery_dining_rounded),
    CategoryIconOption('cake', 'Pâtisserie / Anniversaire', Icons.cake_rounded),
    CategoryIconOption('breakfast_dining', 'Petit-déj', Icons.breakfast_dining_rounded),
    CategoryIconOption('egg', 'Frais & Œufs', Icons.egg_alt_rounded),
    CategoryIconOption('set_meal', 'Poissons', Icons.set_meal_rounded),
    CategoryIconOption('lunch_dining', 'Charcuterie', Icons.lunch_dining_rounded),
    CategoryIconOption('kebab_dining', 'Viandes / BBQ', Icons.kebab_dining_rounded),
    CategoryIconOption('local_pizza', 'Traiteur', Icons.local_pizza_rounded),
    CategoryIconOption('ramen_dining', 'Monde / Asie', Icons.ramen_dining_rounded),
    CategoryIconOption('rice_bowl', 'Pâtes & Riz', Icons.rice_bowl_rounded),
    CategoryIconOption('soup_kitchen', 'Conserves', Icons.soup_kitchen_rounded),
    CategoryIconOption('inventory_2', 'Épicerie', Icons.inventory_2_rounded),
    CategoryIconOption('cookie', 'Goûter', Icons.cookie_rounded),
    CategoryIconOption('icecream', 'Glaces', Icons.icecream_rounded),
    CategoryIconOption('ac_unit', 'Surgelés', Icons.ac_unit_rounded),
    CategoryIconOption('fastfood', 'Apéro / Snack', Icons.fastfood_rounded),
    CategoryIconOption('restaurant', 'Repas', Icons.restaurant_rounded),
    // Boissons
    CategoryIconOption('local_bar', 'Boissons', Icons.local_bar_rounded),
    CategoryIconOption('wine_bar', 'Cave & Vins', Icons.wine_bar_rounded),
    CategoryIconOption('sports_bar', 'Bières', Icons.sports_bar_rounded),
    CategoryIconOption('local_cafe', 'Café & Thé', Icons.local_cafe_rounded),
    CategoryIconOption('water_drop', 'Eaux', Icons.water_drop_rounded),
    // Hygiène & Maison
    CategoryIconOption('spa', 'Hygiène', Icons.spa_rounded),
    CategoryIconOption('face', 'Beauté', Icons.face_retouching_natural_rounded),
    CategoryIconOption('medical_services', 'Pharmacie', Icons.medical_services_rounded),
    CategoryIconOption('cleaning_services', 'Entretien', Icons.cleaning_services_rounded),
    CategoryIconOption('local_laundry_service', 'Lessive', Icons.local_laundry_service_rounded),
    CategoryIconOption('kitchen', 'Cuisine', Icons.kitchen_rounded),
    CategoryIconOption('home', 'Maison', Icons.home_rounded),
    CategoryIconOption('lightbulb', 'Bricolage', Icons.lightbulb_rounded),
    CategoryIconOption('local_florist', 'Fleurs / Jardin', Icons.local_florist_rounded),
    // Famille, Personnes & Événements
    CategoryIconOption('person', 'Personne', Icons.person_rounded),
    CategoryIconOption('groups', 'Groupe', Icons.groups_rounded),
    CategoryIconOption('favorite', 'Cœur / Proche', Icons.favorite_rounded),
    CategoryIconOption('child_care', 'Bébé / Enfant', Icons.child_care_rounded),
    CategoryIconOption('pets', 'Animalerie', Icons.pets_rounded),
    CategoryIconOption('toys', 'Jouets', Icons.toys_rounded),
    CategoryIconOption('card_giftcard', 'Cadeaux', Icons.card_giftcard_rounded),
    CategoryIconOption('celebration', 'Fête / Événement', Icons.celebration_rounded),
    CategoryIconOption('park', 'Noël / Sapin', Icons.park_rounded),
    CategoryIconOption('flight', 'Vacances', Icons.flight_rounded),
    CategoryIconOption('school', 'École / Rentrée', Icons.school_rounded),
    CategoryIconOption('work', 'Travail', Icons.work_rounded),
    CategoryIconOption('checkroom', 'Vêtements', Icons.checkroom_rounded),
    CategoryIconOption('menu_book', 'Papeterie / Livres', Icons.menu_book_rounded),
    CategoryIconOption('directions_car', 'Auto', Icons.directions_car_rounded),
    CategoryIconOption('shopping_bag', 'Courses', Icons.shopping_bag_rounded),
    CategoryIconOption('star', 'Essentiels', Icons.star_rounded),
    CategoryIconOption('category', 'Autre', Icons.category_rounded),
  ];

  /// Palette de 24 couleurs rapides et harmonieuses.
  static const List<String> colorPalette = [
    '#10B981', // Émeraude
    '#22C55E', // Vert frais
    '#84CC16', // Vert lime
    '#14B8A6', // Sarcelle
    '#2DD4BF', // Turquoise
    '#06B6D4', // Cyan
    '#38BDF8', // Bleu ciel
    '#60A5FA', // Bleu clair
    '#3B82F6', // Bleu roi
    '#6366F1', // Indigo
    '#8B5CF6', // Violet
    '#A78BFA', // Lavande
    '#D946EF', // Fuchsia
    '#EC4899', // Magenta
    '#F472B6', // Rose
    '#FB7185', // Corail rose
    '#EF4444', // Rouge
    '#F97316', // Orange
    '#F59E0B', // Ambre
    '#EAB308', // Jaune or
    '#A16207', // Miel / Bois
    '#78716C', // Pierre
    '#64748B', // Ardoise
    '#94A3B8', // Gris doux
  ];

  static IconData iconForName(String name) {
    for (final opt in iconOptions) {
      if (opt.name == name) return opt.icon;
    }
    return Icons.category_rounded;
  }

  ShoppingCategory copyWith({
    String? name,
    String? iconName,
    String? colorHex,
    int? sortOrder,
    CategoryKind? kind,
  }) {
    return ShoppingCategory(
      id: id,
      householdId: householdId,
      name: name ?? this.name,
      iconName: iconName ?? this.iconName,
      colorHex: colorHex ?? this.colorHex,
      sortOrder: sortOrder ?? this.sortOrder,
      kind: kind ?? this.kind,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'household_id': householdId,
        'name': name,
        'icon': iconName,
        'color_hex': colorHex,
        'sort_order': sortOrder,
        'kind': kind.name,
      };

  factory ShoppingCategory.fromJson(Map<String, dynamic> json) =>
      ShoppingCategory(
        id: json['id'] as String,
        householdId: json['household_id'] as String?,
        name: json['name'] as String,
        iconName: json['icon'] as String? ?? 'category',
        colorHex: json['color_hex'] as String? ?? '#64748B',
        sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
        kind: CategoryKind.fromName(json['kind'] as String?),
      );
}
