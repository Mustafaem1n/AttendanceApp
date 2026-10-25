import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yoklama/core/api_error.dart';
import 'package:yoklama/features/auth/user.dart';

import 'helpers.dart';

Future<void> _fillLogin(WidgetTester tester) async {
  await tester.enterText(find.byType(TextFormField).at(0), 'ayse@uni.edu.tr');
  await tester.enterText(find.byType(TextFormField).at(1), 'sifre1234');
  await tester.tap(find.widgetWithText(FilledButton, 'Giriş Yap'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Oturum yoksa giriş ekranı açılır', (tester) async {
    await pumpApp(tester);
    expect(find.text('QR ile hızlı yoklama'), findsOneWidget);
  });

  testWidgets('Klavye açıkken giriş butonu klavyenin üstünde kalır', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester);
    await tester.tap(find.byType(TextFormField).at(1));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    final button = tester.getRect(find.widgetWithText(FilledButton, 'Giriş Yap'));
    expect(button.bottom, lessThanOrEqualTo(640 - 300));
    expect(button.top, greaterThanOrEqualTo(0));
  });

  testWidgets('Boş form gönderilmez, alanlar uyarı verir', (tester) async {
    final repo = await pumpApp(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Giriş Yap'));
    await tester.pumpAndSettle();
    expect(find.text('Bu alan zorunlu'), findsNWidgets(2));
    expect(repo.calls, isEmpty);
  });

  testWidgets('Öğrenci girişi öğrenci ana sayfasına yönlendirir', (tester) async {
    final repo = await pumpApp(tester);
    repo.loginResult = testUser(UserRole.student);
    await _fillLogin(tester);
    expect(find.text('Merhaba, Ayşe'), findsOneWidget);
    expect(find.text('Öğrenci · 2026-2027 Güz'), findsOneWidget);
    expect(find.text('Yoklamaya Katıl'), findsOneWidget);
  });

  testWidgets('Öğretmen girişi öğretmen ana sayfasına yönlendirir', (tester) async {
    final repo = await pumpApp(tester);
    repo.loginResult = testUser(UserRole.admin);
    await _fillLogin(tester);
    expect(find.text('Öğretmen · 2026-2027 Güz'), findsOneWidget);
    expect(find.text('Yoklama Al'), findsOneWidget);
  });

  testWidgets('DEVICE_TAKEN hatası mesaj olarak gösterilir', (tester) async {
    final repo = await pumpApp(tester);
    repo.loginResult = const ApiException('DEVICE_TAKEN', statusCode: 403);
    await _fillLogin(tester);
    expect(find.textContaining('başka bir öğrenci hesabına bağlı'), findsOneWidget);
  });

  testWidgets('DEVICE_MISMATCH cihaz uyuşmazlığı ekranını açar', (tester) async {
    final repo = await pumpApp(tester);
    repo.loginResult = const ApiException(
      'DEVICE_MISMATCH',
      statusCode: 403,
      details: {'device_request_token': 'tok'},
    );
    await _fillLogin(tester);
    expect(find.text('Farklı cihaz'), findsOneWidget);
  });

  testWidgets('Kayıt formu doğrulamaları', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Kayıt ol'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(2), 'a!'); // öğrenci no
    await tester.enterText(fields.at(3), 'gecersiz'); // e-posta
    await tester.enterText(fields.at(4), 'kisa'); // şifre
    await tester.enterText(fields.at(5), 'farkli'); // tekrar
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Kayıt ol'));
    await tester.tap(find.widgetWithText(FilledButton, 'Kayıt ol'));
    await tester.pumpAndSettle();

    expect(find.text('Bu alan zorunlu'), findsNWidgets(2)); // ad, soyad
    expect(find.text('Yalnızca harf ve rakam, 3-32 karakter'), findsOneWidget);
    expect(find.text('Geçerli bir e-posta gir'), findsOneWidget);
    expect(find.text('Şifre en az 8 karakter olmalı'), findsOneWidget);
    expect(find.text('Şifreler eşleşmiyor'), findsOneWidget);
  });

  testWidgets('Çıkış yapınca giriş ekranına dönülür', (tester) async {
    final repo = await pumpApp(tester);
    repo.loginResult = testUser(UserRole.student);
    await _fillLogin(tester);

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.widgetWithText(OutlinedButton, 'Çıkış yap'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Çıkış yap'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Çıkış yap'));
    await tester.pumpAndSettle();

    expect(repo.calls, contains('logout:fid-test-0001')); // bildirim kimliği de silinsin
    expect(find.text('QR ile hızlı yoklama'), findsOneWidget);
  });
}
