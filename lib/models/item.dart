enum ItemStatus {
  active,
  sold,
  archived;

  static ItemStatus fromJson(String value) => ItemStatus.values.firstWhere(
    (e) => e.name == value,
    orElse: () => ItemStatus.active,
  );

  String toJson() => name;
}

class Item {
  final String id;
  final String sellerId;
  final String title;
  final String? description;
  final double price;
  final List<String> images;
  final String? category;
  final ItemStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Item({
    required this.id,
    required this.sellerId,
    required this.title,
    this.description,
    required this.price,
    required this.images,
    this.category,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Item.fromJson(Map<String, dynamic> json) => Item(
    id: json['id'] as String,
    sellerId: json['seller_id'] as String,
    title: json['title'] as String,
    description: json['description'] as String?,
    price: (json['price'] as num).toDouble(),
    images: (json['images'] as List<dynamic>? ?? const [])
        .map((e) => e as String)
        .toList(),
    category: json['category'] as String?,
    status: ItemStatus.fromJson(json['status'] as String),
    createdAt: DateTime.parse(json['created_at'] as String),
    updatedAt: DateTime.parse(json['updated_at'] as String),
  );
}

/// Payload for creating a new item.
class ItemCreate {
  final String title;
  final String? description;
  final double price;
  final List<String> images;
  final String? category;

  const ItemCreate({
    required this.title,
    this.description,
    required this.price,
    this.images = const [],
    this.category,
  });

  Map<String, dynamic> toJson() => {
    'title': title,
    if (description != null) 'description': description,
    'price': price,
    'images': images,
    if (category != null) 'category': category,
  };
}

/// Payload for partial updates; only non-null fields are sent.
class ItemUpdate {
  final String? title;
  final String? description;
  final double? price;
  final List<String>? images;
  final String? category;
  final ItemStatus? status;

  const ItemUpdate({
    this.title,
    this.description,
    this.price,
    this.images,
    this.category,
    this.status,
  });

  Map<String, dynamic> toJson() => {
    if (title != null) 'title': title,
    if (description != null) 'description': description,
    if (price != null) 'price': price,
    if (images != null) 'images': images,
    if (category != null) 'category': category,
    if (status != null) 'status': status!.toJson(),
  };
}
