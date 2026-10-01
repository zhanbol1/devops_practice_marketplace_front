import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marketplace/core/api_exception.dart';
import 'package:marketplace/features/uploads/upload_repository.dart';

class UploadAdapter implements HttpClientAdapter {
  List<int> payload = [];
  RequestOptions? request;
  int status = 201;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    payload = await requestStream!.expand((chunk) => chunk).toList();
    return ResponseBody.fromString(
      jsonEncode(
        status == 201
            ? {'url': 'http://localhost/storage/marketplace/photo.png'}
            : {'detail': 'File size exceeds maximum limit of 5MB.'},
      ),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Dio dio;
  late UploadAdapter adapter;
  late UploadRepository uploads;

  setUp(() {
    adapter = UploadAdapter();
    dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'));
    dio.httpClientAdapter = adapter;
    uploads = UploadRepository(dio);
  });
  tearDown(() => dio.close());

  test('uploads browser image bytes as a named multipart file', () async {
    final bytes = [137, 80, 78, 71, 13, 10, 26, 10, 255, 0, 128];
    final url = await uploads.uploadImage(bytes, filename: 'picked-photo.png');
    expect(url, 'http://localhost/storage/marketplace/photo.png');
    expect(adapter.request!.path, '/uploads/images');
    final payload = latin1.decode(adapter.payload);
    expect(payload, contains('name="file"; filename="picked-photo.png"'));
    expect(payload, contains(latin1.decode(bytes)));
    expect(
      adapter.request!.contentType,
      startsWith('multipart/form-data; boundary='),
    );
  });

  test('image upload errors retain the backend message', () async {
    adapter.status = 400;
    await expectLater(
      uploads.uploadImage([1, 2, 3], filename: 'photo.png'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          'File size exceeds maximum limit of 5MB.',
        ),
      ),
    );
  });
}
