import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/auth_controller.dart';
import 'api_error.dart';
import 'config.dart';
import 'device_identity.dart';
import 'token_store.dart';

BaseOptions _options() => BaseOptions(
  baseUrl: AppConfig.apiBaseUrl,
  connectTimeout: const Duration(seconds: 10),
  receiveTimeout: const Duration(seconds: 15),
  contentType: Headers.jsonContentType,
);

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(_options());
  dio.interceptors.add(
    AuthInterceptor(
      dio: dio,
      refreshDio: Dio(_options()),
      tokens: ref.watch(tokenStoreProvider),
      device: ref.watch(deviceIdentityProvider),
      // Çağrı anında okunur → provider'lar arasında döngü oluşmaz.
      onSessionExpired: () => ref.read(authControllerProvider.notifier).sessionExpired(),
    ),
  );
  return dio;
});

/// Her isteğe `Authorization` ve `X-Install-Id` ekler; süresi dolan access token'ı
/// bir kez yenileyip isteği tekrarlar. Yenilenemezse oturumu kapatır.
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    required this.dio,
    required this.refreshDio,
    required this.tokens,
    required this.device,
    required this.onSessionExpired,
  });

  final Dio dio;
  final Dio refreshDio;
  final TokenStore tokens;
  final DeviceIdentity device;
  final Future<void> Function() onSessionExpired;

  static const _retriedKey = 'auth_retried';
  static const _tokenKey = 'auth_token';

  /// Bu kodlarla gelen 401/403 oturumun bittiği anlamına gelir.
  static const _sessionEndingCodes = {'TOKEN_REVOKED', 'TOKEN_INVALID', 'DEVICE_MISMATCH'};

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    options.headers['X-Install-Id'] = device.installId;
    final access = await tokens.accessToken;
    if (access != null && !options.headers.containsKey('Authorization')) {
      options.headers['Authorization'] = 'Bearer $access';
      options.extra[_tokenKey] = access;
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    final usedToken = options.extra[_tokenKey] as String?;
    final status = err.response?.statusCode;
    final code = err.apiCode;

    if (usedToken == null || options.extra[_retriedKey] == true) {
      return handler.next(err);
    }

    if (status == 401 && code == 'TOKEN_EXPIRED') {
      // Kuyruktaki başka bir istek token'ı zaten yenilemiş olabilir.
      final current = await tokens.accessToken;
      final refreshed = current != null && current != usedToken ? true : await _refresh();
      if (!refreshed) {
        await onSessionExpired();
        return handler.next(err);
      }
      try {
        final retry = options
          ..headers.remove('Authorization')
          ..extra[_retriedKey] = true;
        return handler.resolve(await dio.fetch<dynamic>(retry));
      } on DioException catch (e) {
        return handler.next(e);
      }
    }

    if ((status == 401 || status == 403) && _sessionEndingCodes.contains(code)) {
      await onSessionExpired();
    }
    handler.next(err);
  }

  Future<bool> _refresh() async {
    final refresh = await tokens.refreshToken;
    if (refresh == null) return false;
    try {
      final res = await refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refresh_token': refresh},
        options: Options(headers: {'X-Install-Id': device.installId}),
      );
      await tokens.save(
        access: res.data!['access_token'] as String,
        refresh: res.data!['refresh_token'] as String,
      );
      return true;
    } on DioException catch (e) {
      // Ağ hatasında oturumu kapatma; yalnızca sunucu reddederse kapat.
      if (e.response == null) throw ApiException.fromDio(e);
      return false;
    }
  }
}
