import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yoklama/core/api_error.dart';
import 'package:yoklama/features/auth/user.dart';
import 'package:yoklama/features/courses/models.dart';
import 'package:yoklama/shared/schedule/format.dart';
import 'package:yoklama/shared/schedule/schedule_view.dart';

import '../fakes.dart';
import '../helpers.dart';

/// Pzt–Cum her gün farklı kodlu bir ders: C0 … C4.
List<ScheduleEntry> _week() => [
  for (var d = 0; d < 5; d++) entryOf(d, 9 + d, code: 'C$d', courseId: d + 1),
];

void main() {
  group('Öğretmen ana sayfası', () {
    testWidgets('Ders programım: telefonda haftanın tamamı tek listede', (tester) async {
      setScreenSize(tester, height: 1200);
      final courses = FakeCoursesRepository()..scheduleEntries = _week();
      final auth = await pumpApp(tester, courses: courses);
      await loginAs(tester, auth, UserRole.admin);

      await tester.tap(find.text('Ders programım'));
      await tester.pumpAndSettle();
      expect(find.byType(WeekList), findsOneWidget);
      // Gün sekmesi yok: bütün günler aynı anda görünür
      for (var d = 0; d < 5; d++) {
        expect(find.text('C$d · Matematik I'), findsOneWidget);
      }
      expect(find.text('Pazartesi'), findsOneWidget);
      expect(find.text('Cuma'), findsOneWidget);
      expect(find.text('Cumartesi'), findsNothing); // hafta sonu dersi yok
      expect(find.text('Bugün'), todayWeekday() < 5 ? findsOneWidget : findsNothing);
    });

    testWidgets('Ders programım: geniş ekranda haftalık ızgara', (tester) async {
      setScreenSize(tester, width: 1280, height: 900);
      final courses = FakeCoursesRepository()..scheduleEntries = _week();
      final auth = await pumpApp(tester, courses: courses);
      await loginAs(tester, auth, UserRole.admin);
      await tester.tap(find.text('Ders programım'));
      await tester.pumpAndSettle();

      expect(find.byType(ScheduleGrid), findsOneWidget);
      for (var d = 0; d < 5; d++) {
        expect(find.text('C$d'), findsOneWidget);
      }
      expect(find.text('Pazartesi'), findsOneWidget);
    });

    testWidgets('Aktif dönem yoksa bilgilendirir', (tester) async {
      setScreenSize(tester);
      final auth = await pumpApp(tester, terms: FakeTermsRepository());
      await loginAs(tester, auth, UserRole.admin);
      expect(find.textContaining('Aktif dönem yok\n'), findsOneWidget);
    });
  });

  group('Ders Ekle formu', () {
    Future<FakeCoursesRepository> openForm(WidgetTester tester) async {
      setScreenSize(tester, height: 1000);
      final courses = FakeCoursesRepository();
      final auth = await pumpApp(tester, courses: courses);
      await loginAs(tester, auth, UserRole.admin);
      await tester.tap(find.widgetWithText(TextButton, 'Yeni ders'));
      await tester.pumpAndSettle();
      return courses;
    }

    testWidgets('Doğrulama, satır ekleme/silme ve kaydetme', (tester) async {
      final courses = await openForm(tester);

      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Bu alan zorunlu'), findsNWidgets(2));

      await tester.enterText(find.widgetWithText(TextFormField, 'Ders adı *'), 'Matematik I');
      await tester.enterText(find.widgetWithText(TextFormField, 'Ders kodu *'), 'mat 101');
      await tester.pump();
      expect(find.text('MAT101'), findsOneWidget); // büyük harf, boşluksuz

      // ➕ yeni satır bir sonraki güne aynı saatleri kopyalar; ➖ siler
      await tester.tap(find.byTooltip('Gün/saat ekle'));
      await tester.pumpAndSettle();
      expect(find.text('Salı'), findsOneWidget);
      await tester.tap(find.byTooltip('Bu satırı kaldır').last);
      await tester.pumpAndSettle();
      expect(find.text('Salı'), findsNothing);

      await tester.enterText(find.widgetWithText(TextFormField, 'Şube'), '2');
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(courses.created.single, {
        'code': 'MAT101',
        'name': 'Matematik I',
        'absence_limit': null, // boş bırakıldı → sınır yok
        'qr_auto_enroll': true,
        'section': {
          'name': '2',
          'classroom': null,
          'slots': [
            {'weekday': 0, 'start_time': '09:00', 'end_time': '10:00'},
          ],
        },
      });
      // Kaydedince ders detayına gider
      expect(find.text('MAT101'), findsOneWidget);
      expect(find.text('Şube 2'), findsOneWidget);
    });

    testWidgets('Devamsızlık hakkı opsiyonel olarak girilebilir', (tester) async {
      final courses = await openForm(tester);
      await tester.enterText(find.widgetWithText(TextFormField, 'Ders adı *'), 'Fizik');
      await tester.enterText(find.widgetWithText(TextFormField, 'Ders kodu *'), 'FIZ101');
      final limit = find.widgetWithText(TextFormField, 'Devamsızlık hakkı (opsiyonel)');
      await tester.enterText(limit, '4a'); // yalnızca rakam kabul edilir
      expect(find.descendant(of: limit, matching: find.text('4')), findsOneWidget);
      await tester.enterText(limit, '999');
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('0 ile 500 arasında bir sayı gir'), findsOneWidget);
      expect(courses.created, isEmpty);

      await tester.enterText(limit, '4');
      // QR ile otomatik kayıt varsayılan olarak açık; kapatılabilir
      await tester.ensureVisible(find.text('QR ile otomatik kayıt'));
      await tester.tap(find.text('QR ile otomatik kayıt'));
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(courses.created.single['absence_limit'], 4);
      expect(courses.created.single['qr_auto_enroll'], false);
    });

    testWidgets('Ders düzenlemede QR ile otomatik kayıt kapatılabilir', (tester) async {
      final courses = await openForm(tester);
      await tester.enterText(find.widgetWithText(TextFormField, 'Ders adı *'), 'Fizik');
      await tester.enterText(find.widgetWithText(TextFormField, 'Ders kodu *'), 'FIZ101');
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('QR ile otomatik kayıt: açık'), findsOneWidget);

      await tester.tap(find.byTooltip('Dersi düzenle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('QR ile otomatik kayıt'));
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(courses.updated.single['qr_auto_enroll'], false);
      expect(find.text('QR ile otomatik kayıt: kapalı'), findsOneWidget);
    });

    testWidgets('Saat çakışması ayrıntılı gösterilir', (tester) async {
      final courses = await openForm(tester);
      courses.failWith = const ApiException(
        'SCHEDULE_CONFLICT',
        statusCode: 409,
        details: {
          'conflicts': [
            {
              'weekday': 0,
              'start_time': '09:30',
              'end_time': '11:00',
              'course_code': 'FIZ101',
              'section_name': '2',
            },
          ],
        },
      );
      await tester.enterText(find.widgetWithText(TextFormField, 'Ders adı *'), 'Matematik');
      await tester.enterText(find.widgetWithText(TextFormField, 'Ders kodu *'), 'MAT101');
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(find.text('Bu saatlerde başka bir dersin var.'), findsOneWidget);
      expect(find.text('• FIZ101 Şube 2 · Pazartesi 09:30–11:00'), findsOneWidget);
    });
  });

  group('Öğrenci', () {
    SearchResult mat() => SearchResult(
      courseId: 1,
      code: 'MAT101',
      name: 'Matematik I',
      teacherName: 'Mehmet Hoca',
      sections: [
        Section(id: 10, name: '1', classroom: 'B-204', slots: [slotOf(1, 9, 12)]),
        Section(id: 11, name: '2', slots: [slotOf(2, 13, 16)]),
      ],
    );

    testWidgets('Ders kodu ara → şube seç → katıl', (tester) async {
      setScreenSize(tester, height: 1000);
      final student = FakeStudentRepository()..searchResults = [mat()];
      final auth = await pumpApp(tester, student: student);
      await loginAs(tester, auth, UserRole.student);

      // Başlangıçta ders yok (FR-30)
      expect(find.textContaining('Henüz hiçbir derse kayıtlı değilsin'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Ders Ekle'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'm');
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      expect(find.textContaining('en az 2 karakter'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'mat');
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      expect(student.searches, ['MAT']);
      expect(find.text('MAT101 · Matematik I'), findsOneWidget);
      expect(find.text('Salı 09:00–12:00'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Katıl').first);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Katıl'),
        ),
      );
      await tester.pumpAndSettle();

      expect(student.enrolled, [10]);
      expect(find.text('Kayıtlısın'), findsOneWidget);
      // FR-32: aynı derste diğer şubeye katılamaz
      final other = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Katıl'));
      expect(other.onPressed, isNull);
    });

    testWidgets('Dersten ayrılma', (tester) async {
      setScreenSize(tester);
      final student = FakeStudentRepository()..searchResults = [mat()];
      await student.enroll(10);
      final auth = await pumpApp(tester, student: student);
      await loginAs(tester, auth, UserRole.student);

      // Derslerim artık ana sayfada
      expect(find.text('MAT101 · Matematik I'), findsOneWidget);

      await tester.tap(find.byType(PopupMenuButton<void>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dersten ayrıl'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Dersten ayrıl'),
        ),
      );
      await tester.pumpAndSettle();

      expect(student.left, [110]);
      expect(find.text('Dersten ayrıldın'), findsOneWidget);
      expect(find.textContaining('Henüz hiçbir derse kayıtlı değilsin'), findsOneWidget);
    });
  });
}
