import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../../core/token_store.dart';
import '../auth/user.dart';
import '../device_request/models.dart';

class ProfileRepository {
  ProfileRepository(this._dio, this._tokens);

  final Dio _dio;
  final TokenStore _tokens;

  /// Sunucu diğer oturumları kapatıp bu cihaz için yeni token'lar döner.
  Future<void> changePassword(String current, String next) => guardApi(() async {
    final res = await _dio.put<Map<String, dynamic>>(
      '/me/password',
      data: {'current_password': current, 'new_password': next},
    );
    await _tokens.save(
      access: res.data!['access_token'] as String,
      refresh: res.data!['refresh_token'] as String,
    );
  });

  Future<AppUser> changeEmail(String current, String email) => guardApi(() async {
    final res = await _dio.put<Map<String, dynamic>>(
      '/me/email',
      data: {'current_password': current, 'email': email},
    );
    return AppUser.fromJson(res.data!);
  });

  /// Mevcut (bağlı) cihazdan cihaz değiştirme izni ister.
  Future<MyDeviceRequest> requestTransfer(String message) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/me/device-transfer',
      data: {'message': message},
    );
    return MyDeviceRequest.fromJson(res.data!);
  });

  Future<MyDeviceRequest?> myTransfer() => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>?>('/me/device-transfer');
    return res.data == null ? null : MyDeviceRequest.fromJson(res.data!);
  });
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(dioProvider), ref.watch(tokenStoreProvider)),
);

final myTransferProvider = FutureProvider.autoDispose<MyDeviceRequest?>(
  (ref) => ref.watch(profileRepositoryProvider).myTransfer(),
);
