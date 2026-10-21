import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../api_error.dart';
import '../device_identity.dart';

class PushRepository {
  PushRepository(this._dio, this._device);

  final Dio _dio;
  final DeviceIdentity _device;

  /// Token'ı sunucuya kaydeder; bildirim metni [languageCode] dilinde gelir.
  Future<void> register(String token, String languageCode) => guardApi(
    () => _dio.put<void>(
      '/devices/fcm-token',
      data: {
        'token': token,
        'platform': _device.platform,
        'locale': languageCode == 'en' ? 'en' : 'tr',
      },
    ),
  );
}

final pushRepositoryProvider = Provider<PushRepository>(
  (ref) => PushRepository(ref.watch(dioProvider), ref.watch(deviceIdentityProvider)),
);
