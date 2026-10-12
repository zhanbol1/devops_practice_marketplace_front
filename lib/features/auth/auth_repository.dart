import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/auth_session.dart';

class CodeDelivery {
  const CodeDelivery({
    required this.expiresIn,
    required this.resendAfter,
    required this.requiresPassword,
  });

  final int expiresIn;
  final int resendAfter;
  final bool requiresPassword;
}

class AuthRepository {
  AuthRepository(this._dio, this._session);

  final Dio _dio;
  final AuthSession _session;

  Future<CodeDelivery> requestCode(String email) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/email/request',
        data: {'email': email},
      );
      return CodeDelivery(
        expiresIn: response.data?['expires_in'] as int? ?? 600,
        resendAfter: response.data?['resend_after'] as int? ?? 60,
        requiresPassword: response.data?['requires_password'] as bool? ?? false,
      );
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> verifyCode(String email, String code) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/email/verify',
        data: {'email': email, 'code': code},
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
