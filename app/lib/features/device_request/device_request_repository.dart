import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../../core/storage.dart';
import 'models.dart';

/// Öğrencinin yeni cihazdan talep göndermesi ve durumunu izlemesi.
/// Kimlik doğrulama normal access token ile değil `device_request_token` ile yapılır.
class DeviceRequestRepository {
  DeviceRequestRepository(this._dio, this._secure);

  static const _tokenKey = 'device_request_token';

  final Dio _dio;
  final FlutterSecureStorage _secure;

  /// Uygulama kapanıp açılsa da "beklemede" ekranına dönülebilsin diye saklanır.
  Future<String?> get savedToken => _secure.read(key: _tokenKey);
  Future<void> saveToken(String token) => _secure.write(key: _tokenKey, value: token);
  Future<void> clearToken() => _secure.delete(key: _tokenKey);

  Options _auth(String token) => Options(headers: {'Authorization': 'Bearer $token'});

  /// Bekleyen talep varsa günceller. Dönen uzun ömürlü token saklanır.
  /// [fcmToken]: bu (yeni) cihazın bildirim kimliği; karar bildirimi buraya gelir.
  Future<MyDeviceRequest> send(String token, String message, {String? fcmToken}) =>
      guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/devices/change-requests',
          data: {'message': message, 'fcm_token': ?fcmToken},
          options: _auth(token),
        );
        final newToken = res.data!['device_request_token'] as String?;
        await saveToken(newToken ?? token);
        return MyDeviceRequest.fromJson(res.data!['request'] as Map<String, dynamic>);
      });

  Future<MyDeviceRequest?> mine(String token) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/devices/change-requests/mine',
      options: _auth(token),
    );
    final request = res.data!['request'];
    return request == null ? null : MyDeviceRequest.fromJson(request as Map<String, dynamic>);
  });
}

final deviceRequestRepositoryProvider = Provider<DeviceRequestRepository>(
  (ref) => DeviceRequestRepository(ref.watch(dioProvider), ref.watch(secureStorageProvider)),
);
