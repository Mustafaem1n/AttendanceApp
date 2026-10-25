import 'package:flutter_test/flutter_test.dart';
import 'package:yoklama/core/push/notification_routes.dart';
import 'package:yoklama/features/attendance/models.dart';
import 'package:yoklama/features/attendance/scan_screen.dart';
import 'package:yoklama/features/auth/user.dart';

import '../fakes.dart';
import '../helpers.dart';

void main() {
  group('Bildirime dokununca gidilecek ekran', () {
    final student = testUser(UserRole.student);
    final teacher = testUser(UserRole.admin);
    final admin = testUser(UserRole.superAdmin);

    test('rol ve türe göre', () {
      expect(pathForNotification({'type': 'session_started'}, student), '/student/scan');
      expect(pathForNotification({'type': 'session_started'}, teacher), isNull);
      expect(
        pathForNotification({'type': 'absence_one_left', 'course_id': '3'}, student),
        '/student/courses/3',
      );
      expect(pathForNotification({'type': 'device_request'}, teacher), '/teacher/profile/requests');
      expect(pathForNotification({'type': 'device_request'}, admin), '/super/device-requests');
      expect(
        pathForNotification({
          'type': 'device_request_approved',
          'request_kind': 'transfer',
        }, student),
        '/student/profile/device-transfer',
      );
      // Yeni cihaz talebinin sonucu: o cihaz henüz giriş yapmamıştır
      expect(
        pathForNotification({
          'type': 'device_request_approved',
          'request_kind': 'new_device',
        }, null),
        '/login',
      );
      expect(pathForNotification({'type': 'device_request_rejected'}, null), '/device-request');
      expect(pathForNotification({'type': 'bilinmeyen'}, student), isNull);
    });
  });

  testWidgets('Öğrenci girişinde: bildirim kaydı ve "Yoklamaya Katıl" kısayolu', (tester) async {
    setScreenSize(tester, height: 1400); // Profil sayfasının tamamı kaydırmadan görünsün
    final push = FakePushService();
    final pushRepo = FakePushRepository();
    final shortcuts = FakeShortcuts();
    final auth = await pumpApp(tester, push: push, pushRepo: pushRepo, shortcuts: shortcuts);
    await loginAs(tester, auth, UserRole.student);

    expect(push.enabled, 1);
    expect(pushRepo.registered, [('fid-test-0001', 'tr')]);
    expect(shortcuts.shown, 'Yoklamaya Katıl');

    // Dil İngilizce yapılınca bildirimler İngilizce gelsin
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(pushRepo.registered.last, ('fid-test-0001', 'en'));
    await tester.tap(find.text('Türkçe'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ana sayfa'));
    await tester.pumpAndSettle();

    // FID yenilenince yeniden kaydedilir
    push.refresh.add('fid-yeni-0002');
    await tester.pumpAndSettle();
    expect(pushRepo.registered.last, ('fid-yeni-0002', 'tr'));

    // Çıkışta kimlik sunucudan silinsin diye gönderilir, kısayol kalkar
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await auth.logoutViaProfile(tester);
    expect(auth.calls, contains('logout:fid-test-0001'));
    expect(shortcuts.shown, isNull);
  });

  testWidgets('Öğretmen girişinde kısayol yok', (tester) async {
    setScreenSize(tester);
    final shortcuts = FakeShortcuts()..shown = 'eski';
    final auth = await pumpApp(tester, shortcuts: shortcuts);
    await loginAs(tester, auth, UserRole.admin);
    expect(shortcuts.shown, isNull);
  });

  testWidgets('"Yoklama başladı" bildirimine dokununca tarayıcı açılır', (tester) async {
    setScreenSize(tester);
    final push = FakePushService();
    final attendance = FakeAttendanceRepository()
      ..active = ActiveSession(
        sessionId: 7,
        courseCode: 'MAT101',
        courseName: 'Matematik I',
        endsAt: DateTime(2026, 10, 21, 12),
        alreadyMarked: false,
      );
    final auth = await pumpApp(tester, push: push, attendance: attendance);
    await loginAs(tester, auth, UserRole.student);

    push.onOpened!({'type': 'session_started', 'session_id': '7'});
    await tester.pumpAndSettle();
    expect(find.byType(ScanScreen), findsOneWidget);
  });

  testWidgets('Ana ekran kısayolu doğrudan tarayıcıyı açar (FR-64)', (tester) async {
    setScreenSize(tester);
    final shortcuts = FakeShortcuts();
    final auth = await pumpApp(tester, shortcuts: shortcuts);
    await loginAs(tester, auth, UserRole.student);

    shortcuts.onAction!('scan');
    await tester.pumpAndSettle();
    expect(find.byType(ScanScreen), findsOneWidget);
  });
}
