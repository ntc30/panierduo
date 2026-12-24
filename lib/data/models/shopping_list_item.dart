enum ItemApprovalStatus { approved, pending, rejected }

class ShoppingListItem {
  const ShoppingListItem({
    required this.id,
    required this.listId,
    this.productId,
    required this.name,
    required this.categoryId,
    this.quantity = 1,
    this.unit = 'pièce',
    this.brand,
    this.unitPrice,
    this.store,
    this.photoUrl,
    this.iconEmoji,
    this.note,
    required this.addedByUserId,
    this.isChecked = false,
    this.checkedByUserId,
    this.checkedAt,
    this.approvalStatus = ItemApprovalStatus.approved,
    this.approvedByUserId,
    this.approvedAt,
    this.needsVote = false,
    this.voteTargetUserId,
    this.votes = const {},
    required this.createdAt,
  });

  final String id;
  final String listId;
  final String? productId;
  final String name;
  final String categoryId;
  final double quantity;
  final String unit;
  final String? brand;
  final double? unitPrice;
  /// Magasin optionnel (hérité de l'article ou modifié pour cette liste).
  final String? store;
  final String? photoUrl;
  final String? iconEmoji;
  final String? note;
  final String addedByUserId;
  final bool isChecked;
  final String? checkedByUserId;
  final DateTime? checkedAt;
  final ItemApprovalStatus approvalStatus;
  final String? approvedByUserId;
  final DateTime? approvedAt;
  /// Vrai quand un membre demande l'avis / la validation 👍👎 des autres membres.
  final bool needsVote;
  /// Membre ciblé par la demande d'avis (`null` = tout le foyer).
  final String? voteTargetUserId;
  /// Votes par `userId` : `'up'` (pouce vert) ou `'down'` (pouce rouge).
  final Map<String, String> votes;
  final DateTime createdAt;

  bool get isApproved => approvalStatus == ItemApprovalStatus.approved;
  bool get isPending => approvalStatus == ItemApprovalStatus.pending;
  bool get isRejected => approvalStatus == ItemApprovalStatus.rejected;

  int get thumbsUpCount => votes.values.where((v) => v == 'up').length;
  int get thumbsDownCount => votes.values.where((v) => v == 'down').length;
  String? voteBy(String userId) => votes[userId];

  static Map<String, String> parseVotes(dynamic raw) {
    if (raw is Map) {
      return raw.map(
        (k, v) => MapEntry(k.toString(), v.toString()),
      );
    }
    return const {};
  }

  ShoppingListItem copyWith({
    String? productId,
    String? name,
    String? categoryId,
    double? quantity,
    String? unit,
    String? brand,
    bool clearBrand = false,
    double? unitPrice,
    bool clearPrice = false,
    String? store,
    bool clearStore = false,
    String? photoUrl,
    bool clearPhoto = false,
    String? iconEmoji,
    bool clearIconEmoji = false,
    String? note,
    bool clearNote = false,
    String? addedByUserId,
    bool? isChecked,
    String? checkedByUserId,
    DateTime? checkedAt,
    bool clearChecked = false,
    ItemApprovalStatus? approvalStatus,
    String? approvedByUserId,
    DateTime? approvedAt,
    bool? needsVote,
    String? voteTargetUserId,
    bool clearVoteTarget = false,
    Map<String, String>? votes,
  }) {
    return ShoppingListItem(
      id: id,
      listId: listId,
      productId: productId ?? this.productId,
      name: name ?? this.name,
      categoryId: categoryId ?? this.categoryId,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      brand: clearBrand ? null : (brand ?? this.brand),
      unitPrice: clearPrice ? null : (unitPrice ?? this.unitPrice),
      store: clearStore ? null : (store ?? this.store),
      photoUrl: clearPhoto ? null : (photoUrl ?? this.photoUrl),
      iconEmoji: clearIconEmoji ? null : (iconEmoji ?? this.iconEmoji),
      note: clearNote ? null : (note ?? this.note),
      addedByUserId: addedByUserId ?? this.addedByUserId,
      isChecked: isChecked ?? this.isChecked,
      checkedByUserId: clearChecked ? null : (checkedByUserId ?? this.checkedByUserId),
      checkedAt: clearChecked ? null : (checkedAt ?? this.checkedAt),
      approvalStatus: approvalStatus ?? this.approvalStatus,
      approvedByUserId: approvedByUserId ?? this.approvedByUserId,
      approvedAt: approvedAt ?? this.approvedAt,
      needsVote: needsVote ?? this.needsVote,
      voteTargetUserId: clearVoteTarget
          ? null
          : (voteTargetUserId ?? this.voteTargetUserId),
      votes: votes ?? this.votes,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'list_id': listId,
        'product_id': productId,
        'name': name,
        'category_id': categoryId,
        'quantity': quantity,
        'unit': unit,
        'brand': brand,
        'unit_price': unitPrice,
        'store': store,
        'photo_url': photoUrl,
        'icon_emoji': iconEmoji,
        'note': note,
        'added_by_user_id': addedByUserId,
        'is_checked': isChecked,
        'checked_by_user_id': checkedByUserId,
        'checked_at': checkedAt?.toIso8601String(),
        'approval_status': approvalStatus.name,
        'approved_by_user_id': approvedByUserId,
        'approved_at': approvedAt?.toIso8601String(),
        'needs_vote': needsVote,
        'vote_target_user_id': voteTargetUserId,
        'votes': votes,
        'created_at': createdAt.toIso8601String(),
      };

  factory ShoppingListItem.fromJson(Map<String, dynamic> json) => ShoppingListItem(
        id: json['id'] as String,
        listId: json['list_id'] as String,
        productId: json['product_id'] as String?,
        name: json['name'] as String,
        categoryId: json['category_id'] as String? ?? 'cat_pantry',
        quantity: (json['quantity'] as num?)?.toDouble() ?? 1,
        unit: json['unit'] as String? ?? 'pièce',
        brand: json['brand'] as String?,
        unitPrice: (json['unit_price'] as num?)?.toDouble(),
        store: json['store'] as String?,
        photoUrl: json['photo_url'] as String?,
        iconEmoji: json['icon_emoji'] as String?,
        note: json['note'] as String?,
        addedByUserId: json['added_by_user_id'] as String? ?? 'user_camille',
        isChecked: json['is_checked'] as bool? ?? false,
        checkedByUserId: json['checked_by_user_id'] as String?,
        checkedAt: json['checked_at'] != null
            ? DateTime.tryParse(json['checked_at'] as String)
            : null,
        approvalStatus: ItemApprovalStatus.values.firstWhere(
          (s) => s.name == json['approval_status'],
          orElse: () => ItemApprovalStatus.approved,
        ),
        approvedByUserId: json['approved_by_user_id'] as String?,
        approvedAt: json['approved_at'] != null
            ? DateTime.tryParse(json['approved_at'] as String)
            : null,
        needsVote: json['needs_vote'] as bool? ?? false,
        voteTargetUserId: json['vote_target_user_id'] as String?,
        votes: parseVotes(json['votes']),
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ?? DateTime.now(),
      );
}
