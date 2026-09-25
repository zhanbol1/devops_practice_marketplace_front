import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/config.dart';
import '../../models/chat.dart';

/// Wraps the `/chats/{room_id}/ws` WebSocket: connects with a fresh ID
/// token, decodes incoming JSON messages, and exposes a broadcast stream.
class ChatSocketService {
  ChatSocketService(this.roomId);

  final String roomId;
  WebSocketChannel? _channel;
  StreamSubscription? _subscription;
  final _messageController = StreamController<Message>.broadcast();

  Stream<Message> get messages => _messageController.stream;

  Future<void> connect() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) return;

    final httpBase = Uri.parse(AppConfig.apiV1BaseUrl);
    final wsScheme = httpBase.scheme == 'https' ? 'wss' : 'ws';
    final uri = Uri(
      scheme: wsScheme,
      host: httpBase.host,
      port: httpBase.port,
      path: '${httpBase.path}/chats/$roomId/ws',
      queryParameters: {'token': token},
    );

    _channel = WebSocketChannel.connect(uri);
    _subscription = _channel!.stream.listen(
      (raw) {
        try {
          final data = jsonDecode(raw as String) as Map<String, dynamic>;
          if (data.containsKey('error')) return;
          _messageController.add(Message.fromJson(data));
        } catch (_) {
          // Ignore malformed frames.
        }
      },
      onError: (_) {},
      onDone: () {},
    );
  }

  void send(String text, {String? imageUrl}) {
    _channel?.sink.add(jsonEncode({'text': text, 'image_url': imageUrl}));
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    await _channel?.sink.close();
    await _messageController.close();
  }
}
