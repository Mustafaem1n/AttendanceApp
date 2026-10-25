import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:yoklama/core/clock.dart';
import 'package:yoklama/features/absence/models.dart';
import 'package:yoklama/features/attendance/models.dart';
import 'package:yoklama/features/attendance/qr_screen.dart';
import 'package:yoklama/features/attendance/scan_screen.dart';
import 'package:yoklama/features/attendance/scanner_view.dart';
import 'package:yoklama/features/auth/user.dart';
import 'package:yoklama/features/courses/models.dart';
import 'package:yoklama/features/notifications/notifications_repository.dart';
import 'package:yoklama/features/student/attendance_summary_screen.dart';

import '../fakes.dart';
import '../helpers.dart';

/// 20 Ekim 2026 Salı 10:30 (MAT101 09:00-11:00 sürüyor).
final tuesday1030 = DateTime(2026, 10, 20, 10, 30);

SearchResult mat() => SearchResult(
  courseId: 1,
  code: 'MAT101',
  name: 'Matematik I',
  teacherName: 'Mehmet Hoca',
  sections: [
    Section(id: 10, name: '1', classroom: 'B-204', slots: [slotOf(1, 9, 11)]),
    Section(id: 11, name: '2', slots: [slotOf(2, 13, 16)]),
  ],
);

Future<FakeStudentRepository> enrolledStudent({AbsenceSummary? summary}) async {
  final student = FakeStudentRepository()
    ..searchResults = [mat()]
    ..scheduleEntries = [entryOf(1, 9), entryOf(3, 14, code: 'FIZ101', courseId: 2)];
  await student.enroll(10);
  if (summary != null) student.summaries[1] = summary;
  return student;
}

Widget fakeCamera(Stream<String> codes, ValueChanged<String> onCode) =>
    _FakeCamera(codes: codes, onCode: onCode);

GoRouter routerOf(WidgetTester tester) => GoRouter.of(tester.element(find.byType(Scaffold).first));

void main() {
  testWidgets('Açık yoklama kendiliğinden fark edilir: şerit ve aktif düğme', (tester) async {
    setScreenSize(tester, height: 1000);
    final attendance = FakeAttendanceRepository();
    final auth = await pumpApp(
      tester,
      student: await enrolledStudent(),
      attendance: attendance,
      overrides: [clockProvider.overrideWithValue(() => tuesday1030)],
    );
    await loginAs(tester, auth, UserRole.student);
    expect(find.text('MAT101 yoklaması açık'), findsNothing);

    // Öğretmen yoklamayı açtı; sayfa yenilenmeden 5 sn içinde görünür
    attendance.active = ActiveSession(
      sessionId: 7,
      courseCode: 'MAT101',
      courseName: 'Matematik I',
      endsAt: tuesday1030.add(const Duration(minutes: 10)),
      alreadyMarked: false,
    );
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('MAT101 yoklaması açık'), findsOneWidget);
    expect(find.text('Şimdi katıl'), findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Yoklamaya Katıl'),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('Şimdi / sıradaki ders kartı ve devamsızlık uyarısı', (tester) async {
    setScreenSize(tester, height: 1000);
    var now = tuesday1030;
    final auth = await pumpApp(
      tester,
      student: await enrolledStudent(summary: summaryOf(limit: 2, present: 3, absent: 2)),
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    await loginAs(tester, auth, UserRole.student);

    expect(find.text('Şu an derstesin'), findsOneWidget);
    expect(find.text('MAT101 · Matematik I'), findsWidgets);
    expect(find.text('30 dk kaldı'), findsOneWidget);
    expect(find.text('MAT101: devamsızlık hakkın bitti'), findsOneWidget);

    // Ders bittikten sonra: bugün başka ders yok → sonraki gün (Perşembe FIZ101)
    now = DateTime(2026, 10, 20, 12);
    await tester.drag(find.byType(Scrollable).last, const Offset(0, 300)); // yenile
    await tester.pumpAndSettle();
    expect(find.text('Perşembe'), findsOneWidget);
    expect(find.text('FIZ101 · Matematik I'), findsOneWidget);
  });

  testWidgets('Devam özeti: genel katılım, takvim ve günün oturumları', (tester) async {
    setScreenSize(tester, height: 1400);
    final student = await enrolledStudent(summary: summaryOf(limit: 4, present: 3, absent: 1))
      ..historyItems = [
        AttendanceHistoryItem(
          sessionId: 3,
          courseId: 1,
          courseCode: 'MAT101',
          courseName: 'Matematik I',
          startedAt: DateTime(2026, 10, 13, 9),
          present: false,
        ),
        AttendanceHistoryItem(
          sessionId: 2,
          courseId: 1,
          courseCode: 'MAT101',
          courseName: 'Matematik I',
          startedAt: DateTime(2026, 10, 6, 9),
          present: true,
          manual: true,
        ),
      ];
    final auth = await pumpApp(
      tester,
      student: student,
      overrides: [clockProvider.overrideWithValue(() => tuesday1030)],
    );
    await loginAs(tester, auth, UserRole.student);
    await tester.tap(find.text('Devam özeti'));
    await tester.pumpAndSettle();

    expect(find.byType(AttendanceSummaryScreen), findsOneWidget);
    expect(find.text('Genel katılım'), findsOneWidget);
    expect(find.text('%75'), findsWidgets);
    expect(find.text('Ekim 2026'), findsOneWidget);

    await tester.tap(find.descendant(of: find.byType(GridView), matching: find.text('13')));
    await tester.pumpAndSettle();
    expect(find.textContaining('13 Ekim 2026'), findsOneWidget);
    expect(find.text('09:00 · Gelmedi'), findsOneWidget);
  });

  testWidgets('QR ile derse katılma', (tester) async {
    setScreenSize(tester, height: 1000);
    final camera = StreamController<String>.broadcast();
    addTearDown(camera.close);
    final student = FakeStudentRepository()..searchResults = [mat()];
    final auth = await pumpApp(
      tester,
      student: student,
      overrides: [
        scannerViewProvider.overrideWithValue((onCode) => fakeCamera(camera.stream, onCode)),
      ],
    );
    await loginAs(tester, auth, UserRole.student);
    unawaited(routerOf(tester).push('/student/add-course'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('QR ile katıl'));
    await tester.pumpAndSettle();
    expect(find.text("Katılım QR'ını okut"), findsOneWidget);

    camera.add('YKL1|7|1|abc'); // yoklama QR'ı: katılım değil
    await tester.pumpAndSettle();
    expect(find.text("Bu bir derse katılım QR'ı değil."), findsOneWidget);

    camera.add('YKLJ1|11|MAT101');
    await tester.pumpAndSettle();
    expect(find.textContaining('MAT101 · Şube 2 dersine katılmak istiyor musun?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Katıl').last);
    await tester.pumpAndSettle();
    expect(student.enrolled, [11]);
    expect(find.text('Derse katıldın'), findsOneWidget);
  });

  testWidgets('Yoklama tarayıcısında katılım QR\'ı okutulursa yönlendirir', (tester) async {
    final camera = StreamController<String>.broadcast();
    addTearDown(camera.close);
    final attendance = FakeAttendanceRepository()
      ..active = ActiveSession(
        sessionId: 7,
        courseCode: 'MAT101',
        courseName: 'Matematik I',
        endsAt: DateTime.utc(2030),
        alreadyMarked: false,
      );
    final auth = await pumpApp(
      tester,
      attendance: attendance,
      overrides: [
        scannerViewProvider.overrideWithValue((onCode) => fakeCamera(camera.stream, onCode)),
      ],
    );
    await loginAs(tester, auth, UserRole.student);
    unawaited(routerOf(tester).push('/student/scan'));
    await tester.pumpAndSettle();
    expect(find.byType(ScanScreen), findsOneWidget);
    camera.add('YKLJ1|10|MAT101');
    await tester.pumpAndSettle();
    expect(find.textContaining('Ders Ekle → QR ile katıl'), findsOneWidget);
    expect(attendance.scanned, isEmpty);
  });

  testWidgets('Öğretmen şube sayfasında katılım QR\'ını gösterir', (tester) async {
    final courses = FakeCoursesRepository()
      ..courses = [
        Course(
          id: 1,
          code: 'MAT101',
          name: 'Matematik I',
          sections: [
            Section(id: 10, name: '1', slots: [slotOf(1, 9, 11)]),
          ],
        ),
      ];
    final auth = await pumpApp(tester, courses: courses);
    await loginAs(tester, auth, UserRole.admin);
    routerOf(tester).go('/teacher/courses/1/sections/10');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip("Derse katılım QR'ı"));
    await tester.pumpAndSettle();
    expect(tester.widget<QrPayloadView>(find.byType(QrPayloadView)).payload, 'YKLJ1|10|MAT101');
    expect(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('MAT101 · Şube 1')),
      findsOneWidget,
    );
  });

  testWidgets('Bildirim kutusu: okunmamış rozeti, liste, dokununca ekran', (tester) async {
    final camera = StreamController<String>.broadcast();
    addTearDown(camera.close);
    final inbox = FakeNotificationsRepository([
      InboxItem(
        id: 5,
        type: 'session_started',
        title: 'MAT101 yoklaması başladı',
        body: 'QR kodu okutmak için dokun.',
        data: const {'session_id': '7'},
        createdAt: DateTime(2026, 10, 20, 9, 5),
      ),
      InboxItem(
        id: 4,
        type: 'absence_one_left',
        title: 'MAT101 devamsızlık uyarısı',
        body: 'MAT101 devamsızlık sınırına 1 hakkın kaldı.',
        data: const {'course_id': '1'},
        createdAt: DateTime(2026, 10, 13, 11),
      ),
    ]);
    final auth = await pumpApp(
      tester,
      notifications: inbox,
      overrides: [
        scannerViewProvider.overrideWithValue((onCode) => fakeCamera(camera.stream, onCode)),
      ],
    );
    await loginAs(tester, auth, UserRole.student);
    expect(find.text('2'), findsOneWidget); // rozet

    await tester.tap(find.byTooltip('Bildirimler'));
    await tester.pumpAndSettle();
    expect(find.text('MAT101 yoklaması başladı'), findsOneWidget);
    expect(find.text('MAT101 devamsızlık uyarısı'), findsOneWidget);

    await tester.tap(find.text('MAT101 yoklaması başladı'));
    await tester.pumpAndSettle();
    expect(find.byType(ScanScreen), findsOneWidget);

    // Geri dönünce rozet kalkar (hepsi görüldü)
    routerOf(tester).go('/student');
    await tester.pumpAndSettle();
    expect(find.text('2'), findsNothing);
  });

  testWidgets('Şifremi unuttum açıklaması', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Şifremi unuttum'));
    await tester.pumpAndSettle();
    expect(find.text('Şifreni mi unuttun?'), findsOneWidget);
    expect(find.textContaining('geçici bir şifre'), findsOneWidget);
  });

  testWidgets('Ders hatırlatıcısı: izinle açılır, programdan kurulur, çıkışta silinir', (
    tester,
  ) async {
    setScreenSize(tester, height: 1400);
    final reminders = FakeReminderService()..permission = false;
    final auth = await pumpApp(tester, student: await enrolledStudent(), reminders: reminders);
    await loginAs(tester, auth, UserRole.student);
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();

    // İzin verilmezse açılmaz
    await tester.tap(find.text('Ders hatırlatıcısı'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bildirim izni verilmedi'), findsOneWidget);
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isFalse);
    expect(reminders.scheduled, isEmpty);

    reminders.permission = true;
    await tester.tap(find.text('Ders hatırlatıcısı'));
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isTrue);
    expect(reminders.calls.last, 'schedule:2');

    // Kapatınca silinir
    await tester.tap(find.text('Ders hatırlatıcısı'));
    await tester.pumpAndSettle();
    expect(reminders.calls.last, 'cancel');

    // Çıkışta da silinir
    reminders.calls.clear();
    await auth.logoutViaProfile(tester);
    expect(reminders.calls, contains('cancel'));
  });
}

class _FakeCamera extends StatefulWidget {
  const _FakeCamera({required this.codes, required this.onCode});

  final Stream<String> codes;
  final ValueChanged<String> onCode;

  @override
  State<_FakeCamera> createState() => _FakeCameraState();
}

class _FakeCameraState extends State<_FakeCamera> {
  StreamSubscription<String>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.codes.listen(widget.onCode);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const ColoredBox(color: Colors.black);
}
