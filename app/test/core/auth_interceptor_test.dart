import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yoklama/core/api_client.dart';
import 'package:yoklama/core/token_store.dart';

import '../helpers.dart';

typedef Handler = ResponseBody Function(RequestOptions options);

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);
  final Handler handler;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? _, Future<void>? _) async {
    requests.add(o);
    return handler(o);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, Map<String, dynamic> body) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

ResponseBody _error(int status, String code) => _json(status, {
  'error': {'code': code, 'message': code},
});

void main() {
  late TokenStore tokens;
  late bool expired;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    tokens = TokenStore(const FlutterSecureStorage());
    await tokens.save(access: 'old-access', refresh: 'old-refresh');
    expired = false;
  });

  (Dio, _FakeAdapter, _FakeAdapter) build(Handler api, Handler refresh) {
    final dio = Dio(BaseOptions(baseUrl: 'http://api'));
    final refreshDio = Dio(BaseOptions(baseUrl: 'http://api'));
    final apiAdapter = _FakeAdapter(api);
    final refreshAdapter = _FakeAdapter(refresh);
    dio.httpClientAdapter = apiAdapter;
    refreshDio.httpClientAdapter = refreshAdapter;
    dio.interceptors.add(
      AuthInterceptor(
        dio: dio,
        refreshDio: refreshDio,
        tokens: tokens,
        device: testIdentity,
        onSessionExpired: () async => expired = true,
      ),
    );
    return (dio, apiAdapter, refreshAdapter);
  }

  test('Authorization ve X-Install-Id eklenir', () async {
    final (dio, api, _) = build((_) => _json(200, {}), (_) => _json(200, {}));
    await dio.get<void>('/auth/me');
    final headers = api.requests.single.headers;
    expect(headers['Authorization'], 'Bearer old-access');
    expect(headers['X-Install-Id'], testIdentity.installId);
  });

  test('TOKEN_EXPIRED → refresh → istek yeni token ile tekrarlanır', () async {
    final (dio, api, refresh) = build(
      (o) => o.headers['Authorization'] == 'Bearer new-access'
          ? _json(200, {'ok': true})
          : _error(401, 'TOKEN_EXPIRED'),
      (_) => _json(200, {'access_token': 'new-access', 'refresh_token': 'new-refresh'}),
    );

    final res = await dio.get<Map<String, dynamic>>('/auth/me');

    expect(res.data, {'ok': true});
    expect(api.requests, hasLength(2));
    expect(refresh.requests.single.data, {'refresh_token': 'old-refresh'});
    expect(refresh.requests.single.headers['X-Install-Id'], testIdentity.installId);
    expect(await tokens.refreshToken, 'new-refresh');
    expect(expired, isFalse);
  });

  test('Bayt yanıtında (export) de TOKEN_EXPIRED yakalanıp token yenilenir', () async {
    final (dio, api, refresh) = build(
      (o) => o.headers['Authorization'] == 'Bearer new-access'
          ? ResponseBody.fromBytes([1, 2, 3], 200)
          : _error(401, 'TOKEN_EXPIRED'),
      (_) => _json(200, {'access_token': 'new-access', 'refresh_token': 'new-refresh'}),
    );
    final res = await dio.get<List<int>>(
      '/admin/export',
      options: Options(responseType: ResponseType.bytes),
    );
    expect(res.data, [1, 2, 3]);
    expect(refresh.requests, hasLength(1));
    expect(api.requests, hasLength(2));
  });

  test('Refresh reddedilirse oturum kapanır', () async {
    final (dio, _, _) = build(
      (_) => _error(401, 'TOKEN_EXPIRED'),
      (_) => _error(401, 'TOKEN_REVOKED'),
    );
    await expectLater(dio.get<void>('/auth/me'), throwsA(isA<DioException>()));
    expect(expired, isTrue);
  });

  test('Cihaz geçersizse (DEVICE_MISMATCH) oturum kapanır', () async {
    final (dio, _, refresh) = build((_) => _error(403, 'DEVICE_MISMATCH'), (_) => _json(200, {}));
    await expectLater(dio.get<void>('/auth/me'), throwsA(isA<DioException>()));
    expect(expired, isTrue);
    expect(refresh.requests, isEmpty);
  });

  test('Eşzamanlı 401lerde refresh yalnızca bir kez yapılır', () async {
    final (dio, _, refresh) = build(
      (o) => o.headers['Authorization'] == 'Bearer new-access'
          ? _json(200, {})
          : _error(401, 'TOKEN_EXPIRED'),
      (_) => _json(200, {'access_token': 'new-access', 'refresh_token': 'new-refresh'}),
    );
    await Future.wait([dio.get<void>('/a'), dio.get<void>('/b'), dio.get<void>('/c')]);
    expect(refresh.requests, hasLength(1));
  });
}
