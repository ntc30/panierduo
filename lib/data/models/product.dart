class Product {
  const Product({
    required this.id,
    required this.householdId,
    required this.name,
    required this.defaultCategoryId,
    required this.defaultUnit,
    this.defaultQuantity = 1,
    this.brand,
    this.defaultPrice,
    this.defaultStore,
    this.photoUrl,
    this.iconEmoji,
    this.isFavorite = false,
    this.purchaseCount = 0,
    this.lastPurchasedAt,
  });

  final String id;
  final String householdId;
  final String name;
  final String defaultCategoryId;
  final String defaultUnit;
  final double defaultQuantity;
  final String? brand;
  final double? defaultPrice;
  final String? defaultStore;
  final String? photoUrl;
  final String? iconEmoji;
  final bool isFavorite;
  final int purchaseCount;
  final DateTime? lastPurchasedAt;

  Product copyWith({
    String? name,
    String? defaultCategoryId,
    String? defaultUnit,
    double? defaultQuantity,
    String? brand,
    bool clearBrand = false,
    double? defaultPrice,
    bool clearPrice = false,
    String? defaultStore,
    bool clearStore = false,
    String? photoUrl,
    bool clearPhoto = false,
    String? iconEmoji,
    bool clearIconEmoji = false,
    bool? isFavorite,
    int? purchaseCount,
    DateTime? lastPurchasedAt,
  }) {
    return Product(
      id: id,
      householdId: householdId,
      name: name ?? this.name,
      defaultCategoryId: defaultCategoryId ?? this.defaultCategoryId,
      defaultUnit: defaultUnit ?? this.defaultUnit,
      defaultQuantity: defaultQuantity ?? this.defaultQuantity,
      brand: clearBrand ? null : (brand ?? this.brand),
      defaultPrice: clearPrice ? null : (defaultPrice ?? this.defaultPrice),
      defaultStore: clearStore ? null : (defaultStore ?? this.defaultStore),
      photoUrl: clearPhoto ? null : (photoUrl ?? this.photoUrl),
      iconEmoji: clearIconEmoji ? null : (iconEmoji ?? this.iconEmoji),
      isFavorite: isFavorite ?? this.isFavorite,
      purchaseCount: purchaseCount ?? this.purchaseCount,
      lastPurchasedAt: lastPurchasedAt ?? this.lastPurchasedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'household_id': householdId,
        'name': name,
        'default_category_id': defaultCategoryId,
        'default_unit': defaultUnit,
        'default_quantity': defaultQuantity,
        'brand': brand,
        'default_price': defaultPrice,
        'default_store': defaultStore,
        'photo_url': photoUrl,
        'icon_emoji': iconEmoji,
        'is_favorite': isFavorite,
        'purchase_count': purchaseCount,
        'last_purchased_at': lastPurchasedAt?.toIso8601String(),
      };

  factory Product.fromJson(Map<String, dynamic> json) => Product(
        id: json['id'] as String,
        householdId: json['household_id'] as String,
        name: json['name'] as String,
        defaultCategoryId: json['default_category_id'] as String? ?? 'cat_pantry',
        defaultUnit: json['default_unit'] as String? ?? 'pièce',
        defaultQuantity: (json['default_quantity'] as num?)?.toDouble() ?? 1,
        brand: json['brand'] as String?,
        defaultPrice: (json['default_price'] as num?)?.toDouble(),
        defaultStore: json['default_store'] as String?,
        photoUrl: json['photo_url'] as String?,
        iconEmoji: json['icon_emoji'] as String?,
        isFavorite: json['is_favorite'] as bool? ?? false,
        purchaseCount: (json['purchase_count'] as num?)?.toInt() ?? 0,
        lastPurchasedAt: json['last_purchased_at'] != null
            ? DateTime.tryParse(json['last_purchased_at'] as String)
            : null,
      );
}
