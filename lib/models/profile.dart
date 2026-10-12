import 'item.dart';

class Profile {
  static const adminEmail = 'uca_marketplace_admin@admin.com';

  final String id;
  final String authId;
  final String email;
  final String? avatarUrl;
  final String fullName;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<Item> items;

  bool get isAdmin => email.toLowerCase() == adminEmail;

  const Profile({
    required this.id,
    required this.authId,
    required this.email,
    this.avatarUrl,
    required this.fullName,
    required this.createdAt,
    required this.updatedAt,
    required this.items,
  });

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
    id: json['id'] as String,
    authId: json['auth_id'] as String,
    email: json['email'] as String,
    avatarUrl: json['avatar_url'] as String?,
    fullName: json['full_name'] as String,
    createdAt: DateTime.parse(json['created_at'] as String),
    updatedAt: DateTime.parse(json['updated_at'] as String),
    items: (json['items'] as List<dynamic>? ?? const [])
        .map((e) => Item.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

class ProfilePublic {
  final String id;
  final String fullName;
  final String email;
  final String? avatarUrl;
  final DateTime createdAt;
  final List<Item> items;

  bool get isAdmin => email.toLowerCase() == Profile.adminEmail;

  const ProfilePublic({
    required this.id,
    required this.fullName,
    required this.email,
    this.avatarUrl,
    required this.createdAt,
    required this.items,
  });

  factory ProfilePublic.fromJson(Map<String, dynamic> json) => ProfilePublic(
    id: json['id'] as String,
    fullName: json['full_name'] as String,
    email: json['email'] as String,
    avatarUrl: json['avatar_url'] as String?,
    createdAt: DateTime.parse(json['created_at'] as String),
    items: (json['items'] as List<dynamic>? ?? const [])
        .map((e) => Item.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}
