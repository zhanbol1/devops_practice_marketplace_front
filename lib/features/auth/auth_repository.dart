import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/auth_session.dart';

class AuthRepository {
  AuthRepository(this._dio, this._session);

  final Dio _dio;
  final AuthSession _session;

  Future<void> signIn(String email, String password) =>
      _authenticate('/auth/login', {'email': email, 'password': password});

  Future<void> register(String email, String password, String fullName) =>
      _authenticate('/auth/register', {
        'email': email,
        'password': password,
        'full_name': fullName,
      });

  Future<void> _authenticate(
    String path,
    Map<String, String> credentials,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        path,
        data: credentials,
      );
      final token = response.data?['access_token'];
      if (token is! String || token.isEmpty) {
        throw const ApiException('The server did not return an access token.');
      }
      await _session.signIn(token);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> signOut() => _session.signOut();
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(apiClientProvider),
    ref.read(authSessionProvider),
  );
});
