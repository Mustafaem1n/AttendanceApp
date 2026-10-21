import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:yoklama/features/absence/models.dart';
import 'package:yoklama/features/attendance/models.dart';
import 'package:yoklama/features/auth/user.dart';
import 'package:yoklama/features/courses/models.dart';
import 'package:yoklama/features/teacher/section_detail_screen.dart';
import 'package:yoklama/l10n/app_localizations.dart';
import 'package:yoklama/shared/attendance_bar.dart';

import '../fakes.dart';
import '../helpers.dart';

Future<void> _pumpBar(WidgetTester tester, AbsenceSummary s) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: AttendanceBar(summary: s)),
    ),
  );
}

Color _barColor(WidgetTester tester) =>
    tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).color!;

void main() {
  group('AttendanceBar', () {
    testWidgets('Yeşil / sarı / kırmızı ve kalan hak', (tester) async {
      await _pumpBar(tester, summaryOf(absent: 1));
      expect(find.text('1 / 4 devamsızlık'), findsOneWidget);
      expect(find.text('3 hak kaldı'), findsOneWidget);
      expect(_barColor(tester), const Color(0xFF2E7D32));

      await _pumpBar(tester, summaryOf(absent: 2));
      expect(_barColor(tester), const Color(0xFFE6A100));

      await _pumpBar(tester, summaryOf(absent: 4));
      expect(find.text('Devamsızlık hakkın kalmadı'), findsOneWidget);
      expect(_barColor(tester), const Color(0xFFC62828));

      await _pumpBar(tester, summaryOf(absent: 6));
      expect(find.text('Sınır aşıldı (2 fazla)'), findsOneWidget);
      final bar = tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
      expect(bar.value, 1.0);
    });

    testWidgets('Hak tanımlı değilse bar yok, yalnızca sayılar', (tester) async {
      await _pumpBar(tester, summaryOf(limit: null, present: 4, absent: 3));
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.text('3 devamsızlık · 7 oturum'), findsOneWidget);
    });
  });

  group('Öğrenci', () {
    testWidgets('Derslerim kartında bar; detayda istatistik ve geçmiş', (tester) async {
      setScreenSize(tester, height: 1200);
      final student = FakeStudentRepository()
        ..searchResults = [
          SearchResult(
            courseId: 1,
            code: 'MAT101',
            name: 'Matematik I',
            teacherName: 'Mehmet Hoca',
            sections: [
              Section(id: 10, name: '1', slots: [slotOf(1, 9, 12)]),
            ],
          ),
        ]
        ..summaries[1] = summaryOf(present: 4, absent: 3)
        ..history = [
          MySessionRecord(
            sessionId: 2,
            startedAt: DateTime.utc(2026, 10, 20, 6, 40),
            present: true,
            manual: true,
          ),
          MySessionRecord(
            sessionId: 1,
            startedAt: DateTime.utc(2026, 10, 13, 6, 40),
            present: false,
            manual: false,
          ),
        ];
      await student.enroll(10);
      final auth = await pumpApp(tester, student: student);
      await loginAs(tester, auth, UserRole.student);

      await tester.tap(find.widgetWithText(ActionChip, 'Derslerim'));
      await tester.pumpAndSettle();
      expect(find.text('3 / 4 devamsızlık'), findsOneWidget);
      expect(find.text('1 hak kaldı'), findsOneWidget);

      await tester.tap(find.text('MAT101 · Matematik I'));
      await tester.pumpAndSettle();
      expect(find.text('7'), findsOneWidget); // açılan oturum (kümülatif)
      expect(find.textContaining('Bu derste 4 devamsızlık hakkın var'), findsOneWidget);
      expect(find.text('Oturum geçmişi'), findsOneWidget);
      expect(find.text('elle düzeltildi'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.byIcon(Icons.cancel), findsOneWidget);
    });
  });

  group('Öğretmen', () {
    final day = DateTime.utc(2026, 10, 20, 6, 40);

    SessionSummary session(int id, int present, {bool open = false}) => SessionSummary(
      id: id,
      sectionId: 10,
      courseCode: 'MAT101',
      courseName: 'Matematik I',
      sectionName: '1',
      isOpen: open,
      startedAt: day.subtract(Duration(days: 7 * (3 - id))),
      endsAt: day,
      presentCount: present,
      totalCount: 3,
    );

    RosterEntry entry(int id, String name, bool? present) => RosterEntry(
      recordId: present == null ? null : id,
      studentId: id,
      firstName: name,
      lastName: 'Test',
      present: present,
    );

    Future<FakeAttendanceRepository> openSection(WidgetTester tester) async {
      setScreenSize(tester, height: 1200);
      final courses = FakeCoursesRepository()
        ..courses = [
          Course(
            id: 1,
            code: 'MAT101',
            name: 'Matematik I',
            absenceLimit: 4,
            sections: [
              Section(id: 10, name: '1', slots: [slotOf(1, 9, 12)], studentCount: 3),
            ],
          ),
        ];
      final attendance = FakeAttendanceRepository()
        ..sessions = [session(2, 1), session(1, 3)]
        ..roster = [entry(1, 'Ali', true), entry(2, 'Can', false), entry(3, 'Ece', false)];
      final auth = await pumpApp(tester, courses: courses, attendance: attendance);
      await loginAs(tester, auth, UserRole.admin);
      await tester.tap(find.widgetWithText(ActionChip, 'Derslerim'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Matematik I'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('3 öğrenci'));
      await tester.pumpAndSettle();
      return attendance;
    }

    testWidgets('Oturumlar sekmesi: grafik ve liste', (tester) async {
      await openSection(tester);
      await tester.tap(find.text('Oturumlar'));
      await tester.pumpAndSettle();
      expect(find.byType(ParticipationChart), findsOneWidget);
      expect(find.text('1 / 3 katıldı'), findsOneWidget);
      expect(find.text('3 / 3 katıldı'), findsOneWidget);
    });

    testWidgets('Oturum detayında dokunarak Geldi ↔ Gelmedi, geri alma', (tester) async {
      final attendance = await openSection(tester);
      await tester.tap(find.text('Oturumlar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 / 3 katıldı'));
      await tester.pumpAndSettle();

      expect(find.text('1 / 3 katıldı'), findsOneWidget);
      await tester.tap(find.text('Can Test'));
      await tester.pumpAndSettle();
      expect(attendance.edits, [(2, true)]);
      expect(find.text('Can Test: Geldi olarak değiştirildi'), findsOneWidget);
      expect(find.text('2 / 3 katıldı'), findsOneWidget);
      expect(find.text('Mehmet Hoca değiştirdi'), findsOneWidget);

      await tester.tap(find.text('Geri al'));
      await tester.pumpAndSettle();
      expect(attendance.edits, [(2, true), (2, false)]);
      expect(find.text('1 / 3 katıldı'), findsOneWidget);
    });
  });
}
