class RecipeIngredient {
  const RecipeIngredient({
    required this.name,
    this.quantity = 1,
    this.unit = 'pièce',
    this.category,
    this.store,
    this.icon,
    this.note,
  });

  final String name;
  final double quantity;
  final String unit;
  final String? category;
  final String? store;
  final String? icon;
  final String? note;

  Map<String, dynamic> toJson() => {
        'name': name,
        'quantity': quantity,
        'unit': unit,
        'category': category,
        'store': store,
        'icon': icon,
        'note': note,
      };

  factory RecipeIngredient.fromJson(Map<String, dynamic> json) =>
      RecipeIngredient(
        name: (json['name'] ?? '').toString().trim(),
        quantity: double.tryParse(
              (json['quantity'] ?? '1').toString().replaceAll(',', '.'),
            ) ??
            1,
        unit: (json['unit'] ?? 'pièce').toString().trim().isEmpty
            ? 'pièce'
            : (json['unit'] ?? 'pièce').toString().trim(),
        category: (json['category'] as String?)?.trim(),
        store: (json['store'] as String?)?.trim(),
        icon: (json['icon'] ?? json['icon_emoji'])?.toString().trim(),
        note: (json['note'] as String?)?.trim(),
      );
}

class Recipe {
  const Recipe({
    required this.id,
    required this.householdId,
    required this.createdByUserId,
    this.sourceRequestId,
    this.linkedListId,
    required this.title,
    this.description,
    this.emoji,
    this.imageUrl,
    this.photoUrl,
    this.servings,
    this.prepMinutes,
    this.cookMinutes,
    this.difficulty,
    this.tags = const [],
    this.ingredients = const [],
    this.steps = const [],
    this.tips,
    this.isFavorite = false,
    this.isDone = false,
    this.doneAt,
    required this.createdAt,
  });

  final String id;
  final String householdId;
  final String createdByUserId;
  final String? sourceRequestId;
  final String? linkedListId;
  final String title;
  final String? description;
  final String? emoji;
  /// URL publique HTTPS trouvée par l'IA pour illustrer la recette.
  final String? imageUrl;
  /// Photo locale/uploadée par l'utilisateur (prioritaire si renseignée).
  final String? photoUrl;
  final int? servings;
  final int? prepMinutes;
  final int? cookMinutes;
  final String? difficulty;
  final List<String> tags;
  final List<RecipeIngredient> ingredients;
  final List<String> steps;
  final String? tips;
  final bool isFavorite;
  final bool isDone;
  final DateTime? doneAt;
  final DateTime createdAt;

  /// Meilleure image disponible (photo utilisateur en priorité, sinon URL web).
  String? get displayImage =>
      (photoUrl != null && photoUrl!.isNotEmpty)
          ? photoUrl
          : ((imageUrl != null && imageUrl!.isNotEmpty) ? imageUrl : null);

  Recipe copyWith({
    bool? isFavorite,
    bool? isDone,
    DateTime? doneAt,
    bool clearDoneAt = false,
    String? imageUrl,
    String? photoUrl,
    bool clearPhotoUrl = false,
  }) {
    return Recipe(
      id: id,
      householdId: householdId,
      createdByUserId: createdByUserId,
      sourceRequestId: sourceRequestId,
      linkedListId: linkedListId,
      title: title,
      description: description,
      emoji: emoji,
      imageUrl: imageUrl ?? this.imageUrl,
      photoUrl: clearPhotoUrl ? null : (photoUrl ?? this.photoUrl),
      servings: servings,
      prepMinutes: prepMinutes,
      cookMinutes: cookMinutes,
      difficulty: difficulty,
      tags: tags,
      ingredients: ingredients,
      steps: steps,
      tips: tips,
      isFavorite: isFavorite ?? this.isFavorite,
      isDone: isDone ?? this.isDone,
      doneAt: clearDoneAt ? null : (doneAt ?? this.doneAt),
      createdAt: createdAt,
    );
  }

  int? get totalMinutes {
    if (prepMinutes == null && cookMinutes == null) return null;
    return (prepMinutes ?? 0) + (cookMinutes ?? 0);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'household_id': householdId,
        'created_by_user_id': createdByUserId,
        'source_request_id': sourceRequestId,
        'linked_list_id': linkedListId,
        'title': title,
        'description': description,
        'emoji': emoji,
        'image_url': imageUrl,
        'photo_url': photoUrl,
        'servings': servings,
        'prep_minutes': prepMinutes,
        'cook_minutes': cookMinutes,
        'difficulty': difficulty,
        'tags': tags,
        'ingredients': ingredients.map((i) => i.toJson()).toList(),
        'steps': steps,
        'tips': tips,
        'is_favorite': isFavorite,
        'is_done': isDone,
        'done_at': doneAt?.toIso8601String(),
        'created_at': createdAt.toIso8601String(),
      };

  factory Recipe.fromJson(Map<String, dynamic> json) {
    final rawIngredients = json['ingredients'];
    final ingredients = rawIngredients is List
        ? rawIngredients
            .whereType<Map>()
            .map((e) => RecipeIngredient.fromJson(Map<String, dynamic>.from(e)))
            .where((i) => i.name.isNotEmpty)
            .toList()
        : const <RecipeIngredient>[];

    final rawSteps = json['steps'];
    final steps = rawSteps is List
        ? rawSteps.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList()
        : const <String>[];

    final rawTags = json['tags'];
    final tags = rawTags is List
        ? rawTags.map((e) => e.toString().trim()).where((t) => t.isNotEmpty).toList()
        : const <String>[];

    return Recipe(
      id: json['id'] as String,
      householdId: json['household_id'] as String,
      createdByUserId: json['created_by_user_id'] as String? ?? '',
      sourceRequestId: json['source_request_id'] as String?,
      linkedListId: json['linked_list_id'] as String?,
      title: (json['title'] ?? 'Recette').toString(),
      description: json['description'] as String?,
      emoji: json['emoji'] as String?,
      imageUrl: json['image_url'] as String?,
      photoUrl: json['photo_url'] as String?,
      servings: (json['servings'] as num?)?.toInt(),
      prepMinutes: (json['prep_minutes'] as num?)?.toInt(),
      cookMinutes: (json['cook_minutes'] as num?)?.toInt(),
      difficulty: json['difficulty'] as String?,
      tags: tags,
      ingredients: ingredients,
      steps: steps,
      tips: json['tips'] as String?,
      isFavorite: json['is_favorite'] as bool? ?? false,
      isDone: json['is_done'] as bool? ?? false,
      doneAt: json['done_at'] != null
          ? DateTime.tryParse(json['done_at'] as String)
          : null,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
