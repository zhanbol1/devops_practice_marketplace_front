import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../models/chat.dart';

class ChatRepository {
  ChatRepository(this._dio);

  final Dio _dio;

  Future<ChatRoom> createOrGetRoom(
    String itemId, {
    String? initialMessage,
  }) async {
    try {
      final response = await _dio.post(
        '/chats',
        data: {'item_id': itemId, 'initial_message': initialMessage},
      );
      return ChatRoom.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<List<ChatRoom>> listRooms() async {
    try {
      final response = await _dio.get('/chats');
      return (response.data as List<dynamic>)
          .map((e) => ChatRoom.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> deleteRoom(String roomId) async {
    try {
      await _dio.delete('/chats/$roomId');
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> markRoomRead(String roomId) async {
    try {
      await _dio.post('/chats/$roomId/read');
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<List<Message>> listMessages(
    String roomId, {
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final response = await _dio.get(
        '/chats/$roomId/messages',
        queryParameters: {'limit': limit, 'offset': offset},
      );
      return (response.data as List<dynamic>)
          .map((e) => Message.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
}

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(ref.watch(apiClientProvider));
});
