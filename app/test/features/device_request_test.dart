import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:yoklama/core/api_error.dart';
import 'package:yoklama/features/device_request/device_request_repository.dart';
import 'package:yoklama/features/device_request/device_request_screen.dart';
import 'package:yoklama/features/device_request/models.dart';

import '../helpers.dart';

MyDeviceRequest _request(DeviceRequestStatus status, {String message = 'Telefonum bozuldu'}) =>
    MyDeviceRequest(
      id: 1,
      status: status,
      message: message,
      newDevice: const DeviceSummary(platform: 'ios', model: 'iPhone 17'),
      createdAt: DateTime(2026, 10, 20, 9, 30),
    );

class FakeDeviceRequestRepository extends DeviceRequestRepository {
  FakeDeviceRequestRepository() : super(Dio(), const FlutterSecureStorage());

  Object? mineResult;
  final sent = <String>[];

  @override
  Future<MyDeviceRequest> send(String token, String message, {String? fcmToken}) async {
    sent.add(message);
    await saveToken('long-lived-token');
    mineResult = _request(DeviceRequestStatus.pending, message: message);
    return mineResult! as MyDeviceRequest;
  }

  @override
  Future<MyDeviceRequest?> mine(String token) async {
    final result = mineResult;
    if (result is ApiException) throw result;
    return result as MyDeviceRequest?;
  }
}

Future<FakeDeviceRequestRepository> _openScreen(
  WidgetTester tester, {
  Object? mine,
  Map<String, String> secureValues = const {},
  bool viaLogin = true,
}) async {
  final repo = FakeDeviceRequestRepository()..mineResult = mine;
  await pumpApp(
    tester,
    secureValues: secureValues,
    overrides: [deviceRequestRepositoryProvider.overrideWithValue(repo)],
  );
  if (viaLogin) {
    final context = tester.element(find.byType(Scaffold).first);
    GoRouter.of(context).go('/device-request', extra: 'short-token');
    await tester.pumpAndSettle();
  }
  return repo;
}

void main() {
  testWidgets('Talep yoksa form açılır; gönderince beklemede durumuna geçer', (tester) async {
    final repo = await _openScreen(tester);
    expect(find.text('Farklı cihaz'), findsOneWidget);

    // Boş mesaj gönderilmez
    await tester.tap(find.text('Talebi gönder'));
    await tester.pumpAndSettle();
    expect(find.text('Bu alan zorunlu'), findsOneWidget);
    expect(repo.sent, isEmpty);

    await tester.enterText(find.byType(TextFormField), '  Yeni telefon aldım  ');
    await tester.tap(find.text('Talebi gönder'));
    await tester.pumpAndSettle();

    expect(repo.sent, ['Yeni telefon aldım']);
    expect(find.text('Talebin onay bekliyor'), findsOneWidget);
    expect(find.text('Yeni telefon aldım'), findsOneWidget);
    expect(await repo.savedToken, 'long-lived-token');
  });

  testWidgets('Beklemedeyken periyodik kontrol onayı yakalar', (tester) async {
    final repo = await _openScreen(tester, mine: _request(DeviceRequestStatus.pending));
    expect(find.text('Talebin onay bekliyor'), findsOneWidget);

    repo.mineResult = _request(DeviceRequestStatus.approved);
    await tester.pump(DeviceRequestScreen.defaultPollInterval);
    await tester.pumpAndSettle();

    expect(find.text('Talebin onaylandı'), findsOneWidget);
    expect(await repo.savedToken, isNull); // onaydan sonra token temizlenir

    await tester.tap(find.widgetWithText(FilledButton, 'Giriş Yap'));
    await tester.pumpAndSettle();
    expect(find.text('QR ile hızlı yoklama'), findsOneWidget);
  });

  testWidgets('Reddedilen talep yeniden gönderilebilir', (tester) async {
    final repo = await _openScreen(tester, mine: _request(DeviceRequestStatus.rejected));
    expect(find.text('Talebin reddedildi'), findsOneWidget);

    await tester.tap(find.text('Yeni talep gönder'));
    await tester.pumpAndSettle();
    // Önceki mesaj düzenlenmek üzere forma gelir
    expect(find.widgetWithText(TextFormField, 'Telefonum bozuldu'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Lütfen tekrar bakın');
    await tester.tap(find.text('Talebi gönder'));
    await tester.pumpAndSettle();
    expect(repo.sent, ['Lütfen tekrar bakın']);
    expect(find.text('Talebin onay bekliyor'), findsOneWidget);
  });

  testWidgets('Token süresi dolduysa tekrar giriş istenir', (tester) async {
    await _openScreen(tester, mine: const ApiException('TOKEN_EXPIRED', statusCode: 401));
    expect(find.textContaining('süresi doldu'), findsOneWidget);
  });

  testWidgets('Saklı talep varsa giriş ekranı uyarı gösterir', (tester) async {
    await _openScreen(
      tester,
      mine: _request(DeviceRequestStatus.pending),
      secureValues: {'device_request_token': 'saved-token'},
      viaLogin: false,
    );
    expect(find.text('Bekleyen bir cihaz değişikliği talebin var.'), findsOneWidget);

    await tester.tap(find.text('Durumu gör'));
    await tester.pumpAndSettle();
    expect(find.text('Talebin onay bekliyor'), findsOneWidget);
  });
}
