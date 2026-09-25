import 'package:dio/dio.dart';

/// Normalizes FastAPI's `{"detail": ...}` error shape into something
/// screens can display directly.
class ApiException implements Exception {
  final int? statusCode;
  final String message;

  const ApiException(this.message, {this.statusCode});

  factory ApiException.fromDioError(DioException error) {
    final status = error.response?.statusCode;
    final data = error.response?.data;

    if (data is Map<String, dynamic> && data['detail'] != null) {
      final detail = data['detail'];
      if (detail is String) {
        return ApiException(detail, statusCode: status);
      }
      if (detail is List) {
        // 422 validation errors: [{ "loc": [...], "msg": "...", "type": "..." }]
        final msgs = detail
            .map((e) => (e as Map<String, dynamic>)['msg']?.toString())
            .whereType<String>()
            .join('; ');
        return ApiException(
          msgs.isNotEmpty ? msgs : 'Validation error',
          statusCode: status,
        );
      }
    }

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const ApiException('Connection timed out. Please try again.');
      case DioExceptionType.connectionError:
        return const ApiException(
          'Could not reach the server. Check your connection.',
        );
      default:
        return ApiException(
          error.message ?? 'Something went wrong.',
          statusCode: status,
        );
    }
  }

  @override
  String toString() => message;
}
