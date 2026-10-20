import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../../core/device_identity.dart';
import 'user.dart';

class LoginResult {
  const LoginResult(this.user, this.accessToken, this.refreshToken);
  final AppUser user;
  final String accessToken;
  final String refreshToken;
}

class AuthRepository {
  AuthRepository(this._dio, this._device);

  final Dio _dio;
  final DeviceIdentity _device;

  Future<T> _call<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<LoginResult> login(String identifier, String password) => _call(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/auth/login',
      data: {'identifier': identifier, 'password': password, ..._device.toJson()},
    );
    final data = res.data!;
    return LoginResult(
      AppUser.fromJson(data['user'] as Map<String, dynamic>),
      data['access_token'] as String,
      data['refresh_token'] as String,
    );
  });

  Future<void> register({
    required String firstName,
    required String lastName,
    required String studentNo,
    required String email,
    required String password,
  }) => _call(
    () => _dio.post<void>(
      '/auth/register',
      data: {
        'first_name': firstName,
        'last_name': lastName,
        'student_no': studentNo,
        'email': email,
        'password': password,
      },
    ),
  );

  Future<AppUser> me() => _call(() async {
    final res = await _dio.get<Map<String, dynamic>>('/auth/me');
    return AppUser.fromJson(res.data!);
  });

  Future<void> logout(String refreshToken) =>
      _call(() => _dio.post<void>('/auth/logout', data: {'refresh_token': refreshToken}));
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(dioProvider), ref.watch(deviceIdentityProvider)),
);
