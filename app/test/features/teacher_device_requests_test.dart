import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yoklama/core/api_error.dart';
import 'package:yoklama/features/auth/user.dart';
import 'package:yoklama/features/device_request/models.dart';
import 'package:yoklama/features/teacher/device_requests_repository.dart';

import '../helpers.dart';

AdminDeviceRequest _request(int id, {DeviceRequestStatus status = DeviceRequestStatus.pending}) =>
    AdminDeviceRequest(
      id: id,
      status: status,
      message: 'Telefonum çalındı',
      student: RequestStudent(
        id: 10 + id,
        firstName: 'Ali',
        lastName: 'Veli$id',
        email: 'ali$id@uni.edu.tr',
        studentNo: '2026000$id',
      ),
      oldDevice: const DeviceSummary(platform: 'android', model: 'Pixel 7'),
      newDevice: const DeviceSummary(platform: 'ios', model: 'iPhone 17'),
      createdAt: DateTime(2026, 10, 20, 10),
    );

class FakeAdminRepository extends AdminDeviceRequestsRepository {
  FakeAdminRepository() : super(Dio());

  final requests = [_request(1), _request(2)];
  final decisions = <String>[];
  ApiException? failWith;

  @override
  Future<List<AdminDeviceRequest>> list({DeviceRequestStatus? status}) async =>
      requests.where((r) => status == null || r.status == status).toList();

  Future<void> _decide(int id, DeviceRequestStatus status, String name) async {
    if (failWith != null) throw failWith!;
    decisions.add('$name:$id');
    final i = requests.indexWhere((r) => r.id == id);
    requests[i] = _request(id, status: status);
  }

  @override
  Future<void> approve(int id) => _decide(id, DeviceRequestStatus.approved, 'approve');

  @override
  Future<void> reject(int id) => _decide(id, DeviceRequestStatus.rejected, 'reject');
}

Future<FakeAdminRepository> _openAsTeacher(WidgetTester tester) async {
  tester.view.physicalSize = const Size(960, 3600); // 320 dp genişlik (dar telefon), uzun ekran
  addTearDown(tester.view.reset);
  final repo = FakeAdminRepository();
  final auth = await pumpApp(
    tester,
    overrides: [adminDeviceRequestsRepositoryProvider.overrideWithValue(repo)],
  );
  auth.loginResult = testUser(UserRole.admin);
  await tester.enterText(find.byType(TextFormField).at(0), 'hoca@uni.edu.tr');
  await tester.enterText(find.byType(TextFormField).at(1), 'sifre1234');
  await tester.tap(find.widgetWithText(FilledButton, 'Giriş Yap'));
  await tester.pumpAndSettle();
  return repo;
}

/// Profil → Talepler
Future<void> _openRequests(WidgetTester tester) async {
  await tester.tap(find.text('Profil'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Talepler'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Profil sekmesinde bekleyen talep rozeti; liste eski/yeni cihazı gösterir', (
    tester,
  ) async {
    await _openAsTeacher(tester);
    expect(find.text('2'), findsOneWidget); // alt bardaki Profil rozeti

    await _openRequests(tester);

    expect(find.text('Ali Veli1'), findsOneWidget);
    expect(find.text('"Telefonum çalındı"'), findsNWidgets(2));
    expect(find.text('Pixel 7 (Android)'), findsNWidgets(2));
    expect(find.text('iPhone 17 (iOS)'), findsNWidgets(2));
  });

  testWidgets('Onay: diyalog → onay → liste güncellenir', (tester) async {
    final repo = await _openAsTeacher(tester);
    await _openRequests(tester);

    await tester.tap(find.widgetWithText(FilledButton, 'Onayla').first);
    await tester.pumpAndSettle();
    expect(find.text('Cihaz değişikliği onaylansın mı?'), findsOneWidget);

    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Onayla')));
    await tester.pumpAndSettle();

    expect(repo.decisions, ['approve:1']);
    expect(find.text('Talep onaylandı'), findsOneWidget);
    expect(find.text('Ali Veli1'), findsNothing); // bekleyenler listesinden çıktı
    expect(find.text('Ali Veli2'), findsOneWidget);

    await tester.tap(find.text('Tümü'));
    await tester.pumpAndSettle();
    expect(find.text('Onaylandı'), findsOneWidget);
  });

  testWidgets('Vazgeçilirse karar verilmez; ret de çalışır', (tester) async {
    final repo = await _openAsTeacher(tester);
    await _openRequests(tester);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Reddet').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(repo.decisions, isEmpty);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Reddet').first);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Reddet')));
    await tester.pumpAndSettle();
    expect(repo.decisions, ['reject:1']);
    expect(find.text('Talep reddedildi'), findsOneWidget);
  });

  testWidgets('Başka öğretmen önce karar verdiyse mesaj gösterilir', (tester) async {
    final repo = await _openAsTeacher(tester);
    await _openRequests(tester);

    repo.failWith = const ApiException('REQUEST_ALREADY_DECIDED', statusCode: 409);
    await tester.tap(find.widgetWithText(FilledButton, 'Onayla').first);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Onayla')));
    await tester.pumpAndSettle();
    expect(find.text('Bu talep zaten karara bağlanmış.'), findsOneWidget);
  });
}
