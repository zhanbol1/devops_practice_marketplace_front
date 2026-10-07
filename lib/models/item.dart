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

class ImagePosition {
  final double x;
  final double y;

  const ImagePosition({this.x = 0, this.y = 0});

  factory ImagePosition.fromJson(Map<String, dynamic> json) => ImagePosition(
    x: (json['x'] as num? ?? 0).toDouble().clamp(-1, 1),
    y: (json['y'] as num? ?? 0).toDouble().clamp(-1, 1),
  );

  Map<String, double> toJson() => {'x': x, 'y': y};
}

class Item {
  final String id;
  final String sellerId;
  final String title;
  final String? description;
  final double price;
  final List<String> images;
  final List<ImagePosition> imagePositions;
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
    this.imagePositions = const [],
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
    imagePositions: (json['image_positions'] as List<dynamic>? ?? const [])
        .map((e) => ImagePosition.fromJson(e as Map<String, dynamic>))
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
  final List<ImagePosition> imagePositions;
  final String? category;

  const ItemCreate({
    required this.title,
    this.description,
    required this.price,
    this.images = const [],
    this.imagePositions = const [],
    this.category,
  });

  Map<String, dynamic> toJson() => {
    'title': title,
    if (description != null) 'description': description,
    'price': price,
    'images': images,
    'image_positions': imagePositions
        .map((position) => position.toJson())
        .toList(),
    if (category != null) 'category': category,
  };
}

/// Payload for partial updates; only non-null fields are sent.
class ItemUpdate {
  final String? title;
  final String? description;
  final double? price;
  final List<String>? images;
  final List<ImagePosition>? imagePositions;
  final String? category;
  final ItemStatus? status;

  const ItemUpdate({
    this.title,
    this.description,
    this.price,
    this.images,
    this.imagePositions,
    this.category,
    this.status,
  });

  Map<String, dynamic> toJson() => {
    if (title != null) 'title': title,
    if (description != null) 'description': description,
    if (price != null) 'price': price,
    if (images != null) 'images': images,
    if (imagePositions != null)
      'image_positions': imagePositions!
          .map((position) => position.toJson())
          .toList(),
    if (category != null) 'category': category,
    if (status != null) 'status': status!.toJson(),
  };
}
