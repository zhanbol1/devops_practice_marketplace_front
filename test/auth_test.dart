import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marketplace/core/api_client.dart';
import 'package:marketplace/core/api_exception.dart';
import 'package:marketplace/core/auth_session.dart';
import 'package:marketplace/features/auth/auth_repository.dart';
import 'package:marketplace/models/profile.dart';
import 'package:marketplace/features/items/favorites_controller.dart';
import 'package:marketplace/features/items/items_repository.dart';
import 'package:marketplace/models/item.dart';

class StubAdapter implements HttpClientAdapter {
  int status = 200;
  Map<String, dynamic> body = {
    'access_token': 'backend-jwt',
    'token_type': 'bearer',
  };
  RequestOptions? request;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class AccountItemsRepository extends ItemsRepository {
  AccountItemsRepository(super.dio, this.account);
  final String? account;

  @override
  Future<List<Item>> listFavorites({int limit = 10, int offset = 0}) async =>
      account == null
      ? []
      : [
          Item(
            id: 'favorite-$account',
            sellerId: 'seller',
            title: 'Listing',
            price: 10,
            images: [],
            status: ItemStatus.active,
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  late Map<String, String> storage;
  late AuthSession session;
  late Dio dio;
  late StubAdapter adapter;
  late AuthRepository auth;

  setUp(() {
    storage = {};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = Map<String, dynamic>.from(call.arguments as Map);
          final key = args['key'] as String;
          switch (call.method) {
            case 'read':
              return storage[key];
            case 'write':
              storage[key] = args['value'] as String;
              return null;
            case 'delete':
              storage.remove(key);
              return null;
            default:
              throw UnsupportedError(call.method);
          }
        });
    session = AuthSession(const FlutterSecureStorage());
    adapter = StubAdapter();
    dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'));
    dio.httpClientAdapter = adapter;
    dio.interceptors.add(AuthInterceptor(session));
    auth = AuthRepository(dio, session);
  });

  tearDown(() {
    dio.close();
    session.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
    'verification uses the emailed code and persists the returned JWT',
    () async {
      await auth.verifyCode('user@example.com', '123456');
      expect(adapter.request!.path, '/auth/email/verify');
      expect(adapter.request!.data, {
        'email': 'user@example.com',
        'code': '123456',
      });
      expect(adapter.request!.headers, isNot(contains('Authorization')));
      expect(session.isSignedIn, isTrue);
      expect(storage.values, contains('backend-jwt'));
      await dio.get('/profiles/me');
      expect(adapter.request!.headers['Authorization'], 'Bearer backend-jwt');
    },
  );

  test('request code sends only the email', () async {
    adapter.body = {'expires_in': 600, 'resend_after': 60};
    final delivery = await auth.requestCode('user@example.com');
    expect(adapter.request!.path, '/auth/email/request');
    expect(adapter.request!.data, {'email': 'user@example.com'});
    expect(delivery.expiresIn, 600);
    expect(delivery.resendAfter, 60);
  });

  test(
    'invalid code shows the backend error without creating a session',
    () async {
      adapter.status = 401;
      adapter.body = {'detail': 'Invalid or expired login code.'};
      await expectLater(
        auth.verifyCode('user@example.com', '000000'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Invalid or expired login code.',
          ),
        ),
      );
      expect(session.isSignedIn, isFalse);
      expect(storage, isEmpty);
    },
  );

  test('missing access token does not create a session', () async {
    adapter.body = {};
    await expectLater(
      auth.verifyCode('user@example.com', '123456'),
      throwsA(isA<ApiException>()),
    );
    expect(session.isSignedIn, isFalse);
  });

  test('session restores on restart and sign-out removes its token', () async {
    await session.signIn('saved-jwt');
    final restored = AuthSession(const FlutterSecureStorage());
    await restored.restore();
    expect(restored.accessToken, 'saved-jwt');
    await restored.signOut();
    expect(restored.isSignedIn, isFalse);
    expect(storage, isEmpty);
    restored.dispose();
  });

  test('authenticated 401 clears the session and persisted token', () async {
    await session.signIn('expired-jwt');
    adapter.status = 401;
    adapter.body = {'detail': 'Invalid or expired access token.'};
    await expectLater(dio.get('/profiles/me'), throwsA(isA<DioException>()));
    expect(session.isSignedIn, isFalse);
    expect(storage, isEmpty);
  });

  test('favorites reload when the signed-in account changes', () async {
    final accountSession = AuthSession(const FlutterSecureStorage());
    final container = ProviderContainer(
      overrides: [
        authSessionProvider.overrideWith((ref) => accountSession),
        itemsRepositoryProvider.overrideWith(
          (ref) => AccountItemsRepository(
            dio,
            ref.watch(authSessionProvider).accessToken,
          ),
        ),
      ],
    );
    final subscription = container.listen(
      favoritesControllerProvider,
      (_, _) {},
    );
    await accountSession.signIn('account-a');
    expect(await container.read(favoritesControllerProvider.future), {
      'favorite-account-a',
    });
    await accountSession.signOut();
    expect(await container.read(favoritesControllerProvider.future), isEmpty);
    await accountSession.signIn('account-b');
    expect(await container.read(favoritesControllerProvider.future), {
      'favorite-account-b',
    });
    subscription.close();
    container.dispose();
  });

  test('backend profile parses auth_id and avatar_url', () {
    final profile = Profile.fromJson({
      'id': 'profile-id',
      'auth_id': 'auth-id',
      'email': 'user@example.com',
      'full_name': 'Example User',
      'avatar_url': null,
      'created_at': '2026-10-01T10:00:00Z',
      'updated_at': '2026-10-01T10:00:00Z',
      'items': [],
    });
    expect(profile.authId, 'auth-id');
    expect(profile.items, isEmpty);
  });
}
