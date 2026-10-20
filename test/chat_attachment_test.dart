import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marketplace/features/chat/chat_repository.dart';
import 'package:marketplace/features/chat/chat_room_screen.dart';
import 'package:marketplace/features/chat/chat_socket_service.dart';
import 'package:marketplace/features/profile/profile_repository.dart';
import 'package:marketplace/models/chat.dart';
import 'package:marketplace/models/item.dart';
import 'package:marketplace/models/profile.dart';

final now = DateTime(2026, 10, 1);
final room = ChatRoom(
  id: 'existing-room',
  itemId: 'new-item',
  buyerId: 'buyer',
  sellerId: 'seller',
  createdAt: now,
  updatedAt: now,
  item: Item(
    id: 'new-item',
    sellerId: 'seller',
    title: 'New item',
    price: 100,
    images: const ['https://images.example/new.png'],
    status: ItemStatus.active,
    createdAt: now,
    updatedAt: now,
  ),
);

class FakeChatRepository extends ChatRepository {
  FakeChatRepository({this.history}) : super(Dio());
  final List<Message>? history;
  @override
  Future<List<Message>> listMessages(
    String roomId, {
    int limit = 50,
    int offset = 0,
  }) async =>
      history ??
      [
        Message(
          id: 'old-message',
          roomId: roomId,
          senderId: 'seller',
          text: 'Earlier conversation',
          createdAt: now,
        ),
      ];
}

class FakeChatSocket extends ChatSocketService {
  FakeChatSocket() : super(room.id, accessToken: () => null);
  final controller = StreamController<Message>.broadcast();
  final sent = <({String text, String? imageUrl})>[];
  @override
  Stream<Message> get messages => controller.stream;
  @override
  Future<void> connect() async {}
  @override
  void send(String text, {String? imageUrl}) =>
      sent.add((text: text, imageUrl: imageUrl));
  @override
  Future<void> dispose() => controller.close();
}

class FakeProfiles extends ProfileRepository {
  FakeProfiles() : super(Dio());
  @override
  Future<ProfilePublic> getPublicProfile(String userId) async => ProfilePublic(
    id: userId,
    fullName: 'Seller',
    email: 'seller@example.com',
    createdAt: now,
    items: const [],
  );
}

// Serve a local PNG for network images without accessing a server.
class ImageClient extends Fake implements HttpClient {
  @override
  bool autoUncompress = true;
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => ImageRequest();
}

class ImageRequest extends Fake implements HttpClientRequest {
  @override
  HttpHeaders get headers => ImageHeaders();
  @override
  Future<HttpClientResponse> close() async => ImageResponse();
}

class ImageHeaders extends Fake implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}
}

class ImageResponse extends Stream<List<int>> implements HttpClientResponse {
  final bytes = File('web/favicon.png').readAsBytesSync();
  @override
  int get statusCode => 200;
  @override
  int get contentLength => bytes.length;
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream.value(bytes).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<FakeChatSocket> openChat(
    WidgetTester tester, {
    required bool fromListing,
    ChatRoom? chatRoom,
    List<Message>? history,
  }) async {
    final socket = FakeChatSocket();
    await HttpOverrides.runZoned(() async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            chatRepositoryProvider.overrideWithValue(
              FakeChatRepository(history: history),
            ),
            chatSocketFactoryProvider.overrideWithValue((_) => socket),
            profileRepositoryProvider.overrideWithValue(FakeProfiles()),
            myProfileProvider.overrideWith(
              (ref) async => Profile(
                id: 'buyer',
                authId: 'buyer',
                email: 'buyer@example.com',
                fullName: 'Buyer',
                createdAt: now,
                updatedAt: now,
                items: const [],
              ),
            ),
          ],
          child: MaterialApp(
            home: ChatRoomScreen(
              roomId: room.id,
              room: chatRoom ?? room,
              attachListing: fromListing,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }, createHttpClient: (_) => ImageClient());
    if (history == null) {
      expect(find.text('Earlier conversation'), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
    return socket;
  }

  testWidgets(
    'listing navigation attaches the new photo once in an existing chat',
    (tester) async {
      final socket = await openChat(tester, fromListing: true);
      expect(find.text('Sent with your next message'), findsOneWidget);
      await tester.enterText(
        find.byType(TextField),
        'Is this new item available?',
      );
      await tester.tap(find.byIcon(Icons.send));
      await tester.pump();
      expect(socket.sent.single.imageUrl, room.item!.images.first);
      expect(find.text('Sent with your next message'), findsNothing);
      await tester.enterText(find.byType(TextField), 'Another question');
      await tester.tap(find.byIcon(Icons.send));
      expect(socket.sent.last.imageUrl, isNull);
    },
  );

  testWidgets('opening existing chat normally does not attach a photo', (
    tester,
  ) async {
    final socket = await openChat(tester, fromListing: false);
    expect(find.text('Sent with your next message'), findsNothing);
    expect(find.text('Seller'), findsOneWidget);
    expect(find.text('New item'), findsNothing);
    await tester.enterText(find.byType(TextField), 'Hello again');
    await tester.tap(find.byIcon(Icons.send));
    expect(socket.sent.single.imageUrl, isNull);
  });

  testWidgets('deleted listing keeps history and labels its deleted photo', (
    tester,
  ) async {
    final deletedRoom = ChatRoom.fromJson({
      'id': room.id,
      'item_id': null,
      'buyer_id': 'buyer',
      'seller_id': 'seller',
      'created_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
      'item': null,
    });
    final deletedPhoto = Message.fromJson({
      'id': 'photo-message',
      'room_id': room.id,
      'sender_id': 'seller',
      'text': 'Earlier conversation',
      'image_url': null,
      'image_deleted': true,
      'created_at': now.toIso8601String(),
    });
    final socket = await openChat(
      tester,
      fromListing: true,
      chatRoom: deletedRoom,
      history: [deletedPhoto],
    );
    expect(find.text('Deleted image'), findsOneWidget);
    expect(find.text('Earlier conversation'), findsOneWidget);
    expect(find.text('Sent with your next message'), findsNothing);
    expect(find.byType(Image), findsNothing);
    await tester.enterText(find.byType(TextField), 'We can still chat');
    await tester.tap(find.byIcon(Icons.send));
    expect(socket.sent.single.text, 'We can still chat');
    expect(socket.sent.single.imageUrl, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('deleted photo stays labeled when the thread has a newer item', (
    tester,
  ) async {
    await openChat(
      tester,
      fromListing: false,
      history: [
        Message(
          id: 'deleted-photo',
          roomId: room.id,
          senderId: 'seller',
          text: 'Question about the old item',
          imageDeleted: true,
          createdAt: now,
        ),
      ],
    );
    expect(find.text('Deleted image'), findsOneWidget);
    expect(find.text('Question about the old item'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chat remains laid out when the keyboard opens', (tester) async {
    addTearDown(tester.view.resetViewInsets);
    await openChat(tester, fromListing: false);

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();

    expect(find.text('Earlier conversation'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('removing the listing preview sends text without a photo', (
    tester,
  ) async {
    final socket = await openChat(tester, fromListing: true);
    await tester.tap(find.byTooltip('Remove photo'));
    await tester.pump();
    expect(find.text('Sent with your next message'), findsNothing);
    await tester.enterText(find.byType(TextField), 'Just text');
    await tester.tap(find.byIcon(Icons.send));
    expect(socket.sent.single.imageUrl, isNull);
  });
}
