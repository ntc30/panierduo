import 'package:flutter/material.dart';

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
  });

  final String id;
  final String? householdId; // null = globale
  final String name;
  final String iconName;
  final String colorHex;
  final int sortOrder;

  bool get isGlobal => householdId == null;

  IconData get iconData => iconForName(iconName);

  /// Catalogue complet d'icônes disponibles pour les rayons.
  static const List<CategoryIconOption> iconOptions = [
    // Alimentaire & frais
    CategoryIconOption('eco', 'Fruits & Légumes', Icons.eco_rounded),
    CategoryIconOption('grass', 'Bio / Végé', Icons.grass_rounded),
    CategoryIconOption('bakery_dining', 'Boulangerie', Icons.bakery_dining_rounded),
    CategoryIconOption('cake', 'Pâtisserie', Icons.cake_rounded),
    CategoryIconOption('breakfast_dining', 'Petit-déj', Icons.breakfast_dining_rounded),
    CategoryIconOption('egg', 'Frais & Œufs', Icons.egg_alt_rounded),
    CategoryIconOption('set_meal', 'Poissons', Icons.set_meal_rounded),
    CategoryIconOption('lunch_dining', 'Charcuterie', Icons.lunch_dining_rounded),
    CategoryIconOption('kebab_dining', 'Viandes', Icons.kebab_dining_rounded),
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
    // Famille & Divers
    CategoryIconOption('child_care', 'Bébé', Icons.child_care_rounded),
    CategoryIconOption('pets', 'Animalerie', Icons.pets_rounded),
    CategoryIconOption('toys', 'Jouets', Icons.toys_rounded),
    CategoryIconOption('checkroom', 'Vêtements', Icons.checkroom_rounded),
    CategoryIconOption('menu_book', 'Papeterie', Icons.menu_book_rounded),
    CategoryIconOption('directions_car', 'Auto', Icons.directions_car_rounded),
    CategoryIconOption('card_giftcard', 'Cadeaux', Icons.card_giftcard_rounded),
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
  }) {
    return ShoppingCategory(
      id: id,
      householdId: householdId,
      name: name ?? this.name,
      iconName: iconName ?? this.iconName,
      colorHex: colorHex ?? this.colorHex,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'household_id': householdId,
        'name': name,
        'icon': iconName,
        'color_hex': colorHex,
        'sort_order': sortOrder,
      };

  factory ShoppingCategory.fromJson(Map<String, dynamic> json) =>
      ShoppingCategory(
        id: json['id'] as String,
        householdId: json['household_id'] as String?,
        name: json['name'] as String,
        iconName: json['icon'] as String? ?? 'category',
        colorHex: json['color_hex'] as String? ?? '#64748B',
        sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      );
}
