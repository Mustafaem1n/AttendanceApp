import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yoklama/core/api_error.dart';
import 'package:yoklama/features/auth/user.dart';
import 'package:yoklama/features/device_request/models.dart';
import 'package:yoklama/features/teacher/device_requests_repository.dart';

import '../fakes.dart';
import '../helpers.dart';

Future<void> _openProfile(WidgetTester tester) async {
  await tester.tap(find.text('Profil'));
  await tester.pumpAndSettle();
}

Finder _dialogButton(String text) => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.widgetWithText(FilledButton, text),
);

void main() {
  testWidgets('Alt bar: Ana sayfa · Ders programım · Profil', (tester) async {
    setScreenSize(tester);
    final auth = await pumpApp(tester);
    await loginAs(tester, auth, UserRole.student);
    expect(find.byType(NavigationBar), findsOneWidget);
    for (final label in ['Ana sayfa', 'Ders programım', 'Profil']) {
      expect(find.text(label), findsOneWidget);
    }
    // Ana sayfada Derslerim listesi var, program yok
    expect(find.text('Derslerim'), findsOneWidget);
  });

  testWidgets('Şifre değiştirme: doğrulama, hata ve başarı', (tester) async {
    setScreenSize(tester, height: 1000);
    final profile = FakeProfileRepository();
    final auth = await pumpApp(tester, profile: profile);
    await loginAs(tester, auth, UserRole.student);
    await _openProfile(tester);

    await tester.tap(find.text('Şifreyi değiştir'));
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(fields.at(0), 'eski-sifre');
    await tester.enterText(fields.at(1), 'kisa');
    await tester.enterText(fields.at(2), 'baska');
    await tester.tap(_dialogButton('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Şifre en az 8 karakter olmalı'), findsOneWidget);
    expect(find.text('Şifreler eşleşmiyor'), findsOneWidget);

    await tester.enterText(fields.at(1), 'yeni-sifre-1');
    await tester.enterText(fields.at(2), 'yeni-sifre-1');
    profile.failWith = const ApiException('WRONG_PASSWORD', statusCode: 400);
    await tester.tap(_dialogButton('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Mevcut şifre hatalı.'), findsOneWidget);

    profile.failWith = null;
    await tester.tap(_dialogButton('Kaydet'));
    await tester.pumpAndSettle();
    expect(profile.calls, ['password:eski-sifre>yeni-sifre-1']);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.textContaining('Şifren güncellendi'), findsOneWidget);
  });

  testWidgets('E-posta değiştirilince profilde yeni adres görünür', (tester) async {
    setScreenSize(tester, height: 1000);
    final profile = FakeProfileRepository();
    final auth = await pumpApp(tester, profile: profile);
    await loginAs(tester, auth, UserRole.student);
    await _openProfile(tester);

    await tester.tap(find.text('E-postayı değiştir'));
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(fields.at(0), 'yeni@uni.edu.tr');
    await tester.enterText(fields.at(1), 'sifre1234');
    await tester.tap(_dialogButton('Kaydet'));
    await tester.pumpAndSettle();
    expect(profile.calls, ['email:yeni@uni.edu.tr']);
    expect(find.text('yeni@uni.edu.tr'), findsWidgets);
  });

  testWidgets('Öğrenci: cihaz değişikliği talebi gönderir, onaylanınca çıkış önerilir', (
    tester,
  ) async {
    setScreenSize(tester, height: 1000);
    final profile = FakeProfileRepository();
    final auth = await pumpApp(tester, profile: profile);
    await loginAs(tester, auth, UserRole.student);
    await _openProfile(tester);
    await tester.tap(find.text('Cihaz değişikliği talebi'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Talebi gönder'));
    await tester.pumpAndSettle();
    expect(find.text('Bu alan zorunlu'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Yeni telefon aldım');
    await tester.tap(find.text('Talebi gönder'));
    await tester.pumpAndSettle();
    expect(profile.calls, ['transfer:Yeni telefon aldım']);
    expect(find.text('Talebin onay bekliyor'), findsOneWidget);
    expect(find.text('Sebebi güncelle'), findsOneWidget);

    // Öğretmen onayladı: form kalkar, "bu cihazdan çıkış yap" çıkar
    profile.transfer = MyDeviceRequest(
      id: 1,
      kind: DeviceRequestKind.transfer,
      status: DeviceRequestStatus.approved,
      message: 'Yeni telefon aldım',
      createdAt: DateTime(2026, 10, 21),
    );
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Talebin onaylandı'), findsOneWidget); // profildeki durum
    await tester.tap(find.text('Cihaz değişikliği talebi'));
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNothing);
    await tester.tap(find.text('Bu cihazdan çıkış yap'));
    await tester.pumpAndSettle();
    await tester.tap(_dialogButton('Çıkış yap'));
    await tester.pumpAndSettle();
    expect(find.text('QR ile hızlı yoklama'), findsOneWidget); // giriş ekranı
  });

  testWidgets('Yeni cihazda "önce eski cihazdan çıkış yap" hatası', (tester) async {
    final auth = await pumpApp(tester);
    auth.loginResult = const ApiException('LOGOUT_REQUIRED', statusCode: 403);
    await tester.enterText(find.byType(TextFormField).at(0), '20261234');
    await tester.enterText(find.byType(TextFormField).at(1), 'sifre1234');
    await tester.tap(find.widgetWithText(FilledButton, 'Giriş Yap'));
    await tester.pumpAndSettle();
    expect(find.textContaining('önce eski cihazından çıkış yapmalısın'), findsOneWidget);
  });

  testWidgets('Öğretmen: Profil → Talepler; izin talebi ayrı gösterilir', (tester) async {
    setScreenSize(tester, height: 1400);
    final admin = _AdminRepo();
    final auth = await pumpApp(
      tester,
      overrides: [adminDeviceRequestsRepositoryProvider.overrideWithValue(admin)],
    );
    await loginAs(tester, auth, UserRole.admin);
    await _openProfile(tester);
    expect(find.text('Talepler'), findsOneWidget);
    expect(
      find.byType(Badge).evaluate().every((b) => !(b.widget as Badge).isLabelVisible),
      isTrue,
      reason: 'karar verilemeyen talep rozette sayılmaz',
    );
    expect(find.text('Cihaz değişikliği talebi'), findsNothing); // öğretmende yok

    await tester.tap(find.text('Talepler'));
    await tester.pumpAndSettle();
    expect(find.text('Cihaz değiştirme izni'), findsOneWidget);
    expect(find.text('Öğrenci izni kullanınca belli olacak'), findsOneWidget);
    // İzin talebine yalnızca super admin karar verir: öğretmen görür ama karar veremez
    expect(find.textContaining('sistem yöneticisi onaylar'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Onayla'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Reddet'), findsNothing);
  });
}

class _AdminRepo extends AdminDeviceRequestsRepository {
  _AdminRepo() : super(Dio());

  @override
  Future<List<AdminDeviceRequest>> list({DeviceRequestStatus? status}) async => [
    AdminDeviceRequest(
      id: 1,
      kind: DeviceRequestKind.transfer,
      status: DeviceRequestStatus.pending,
      message: 'Yeni telefon aldım',
      student: const RequestStudent(
        id: 5,
        firstName: 'Can',
        lastName: 'Demir',
        email: 'can@uni.edu.tr',
        studentNo: '20260003',
      ),
      oldDevice: const DeviceSummary(platform: 'ios', model: 'iPhone 16'),
      createdAt: DateTime(2026, 10, 21, 10),
      canDecide: false,
    ),
  ];
}
