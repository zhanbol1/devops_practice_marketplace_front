import 'item.dart';

class Message {
  final String id;
  final String roomId;
  final String senderId;
  final String text;
  final String? imageUrl;
  final bool imageDeleted;
  final DateTime createdAt;

  const Message({
    required this.id,
    required this.roomId,
    required this.senderId,
    required this.text,
    this.imageUrl,
    this.imageDeleted = false,
    required this.createdAt,
  });

  factory Message.fromJson(Map<String, dynamic> json) => Message(
    id: json['id'] as String,
    roomId: json['room_id'] as String,
    senderId: json['sender_id'] as String,
    text: json['text'] as String,
    imageUrl: json['image_url'] as String?,
    imageDeleted: json['image_deleted'] as bool? ?? false,
    createdAt: DateTime.parse(json['created_at'] as String),
  );
}

class ChatRoom {
  final String id;
  final String? itemId;
  final String buyerId;
  final String sellerId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final Item? item;
  final Message? lastMessage;
  final int unreadCount;

  const ChatRoom({
    required this.id,
    required this.itemId,
    required this.buyerId,
    required this.sellerId,
    required this.createdAt,
    required this.updatedAt,
    required this.item,
    this.lastMessage,
    this.unreadCount = 0,
  });

  factory ChatRoom.fromJson(Map<String, dynamic> json) => ChatRoom(
    id: json['id'] as String,
    itemId: json['item_id'] as String?,
    buyerId: json['buyer_id'] as String,
    sellerId: json['seller_id'] as String,
    createdAt: DateTime.parse(json['created_at'] as String),
    updatedAt: DateTime.parse(json['updated_at'] as String),
    item: json['item'] == null
        ? null
        : Item.fromJson(json['item'] as Map<String, dynamic>),
    lastMessage: json['last_message'] == null
        ? null
        : Message.fromJson(json['last_message'] as Map<String, dynamic>),
    unreadCount: json['unread_count'] as int? ?? 0,
  );

  /// Returns the id of the participant on the other side of [currentUserId].
  String otherParticipantId(String currentUserId) =>
      currentUserId == buyerId ? sellerId : buyerId;
}
