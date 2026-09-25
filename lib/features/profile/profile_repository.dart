import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../models/profile.dart';

class ProfileRepository {
  ProfileRepository(this._dio);

  final Dio _dio;

  Future<Profile> getMyProfile() async {
    try {
      final response = await _dio.get('/profiles/me');
      return Profile.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<Profile> updateMyProfile({String? fullName, String? avatarUrl}) async {
    try {
      final response = await _dio.put(
        '/profiles/me',
        data: {
          if (fullName != null) 'full_name': fullName,
          if (avatarUrl != null) 'avatar_url': avatarUrl,
        },
      );
      return Profile.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> registerFcmToken(String fcmToken) async {
    try {
      await _dio.post('/profiles/me/fcm-token', data: {'fcm_token': fcmToken});
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<ProfilePublic> getPublicProfile(String userId) async {
    try {
      final response = await _dio.get('/profiles/$userId');
      return ProfilePublic.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(ref.watch(apiClientProvider));
});

final myProfileProvider = FutureProvider.autoDispose<Profile>((ref) {
  return ref.watch(profileRepositoryProvider).getMyProfile();
});
