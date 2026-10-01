import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_session.dart';
import 'config.dart';

/// Adds the backend JWT and clears an expired or rejected session.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._session);

  final AuthSession _session;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = _session.accessToken;
    if (token != null && !options.path.startsWith('/auth/')) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final token = _session.accessToken;
    if (err.response?.statusCode == 401 &&
        token != null &&
        err.requestOptions.headers['Authorization'] == 'Bearer $token') {
      try {
        await _session.signOut();
      } catch (_) {
        // The in-memory session is cleared even if storage is unavailable.
      }
    }
    handler.next(err);
  }
}

final apiClientProvider = Provider<Dio>((ref) {
  // Rebuild repository data when the signed-in account changes.
  final session = ref.watch(authSessionProvider);
  final dio = Dio(
    BaseOptions(
      baseUrl: AppConfig.apiV1BaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
    ),
  );
  dio.interceptors.add(AuthInterceptor(session));
  ref.onDispose(() => dio.close());
  return dio;
});
