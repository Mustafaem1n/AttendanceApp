import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:yoklama/core/clock.dart';
import 'package:yoklama/features/absence/models.dart';
import 'package:yoklama/features/accounts/accounts_repository.dart';
import 'package:yoklama/features/attendance/attendance_repository.dart';
import 'package:yoklama/features/attendance/models.dart';
import 'package:yoklama/features/auth/user.dart';
import 'package:yoklama/features/courses/models.dart';
import 'package:yoklama/features/dashboard/dashboard_repository.dart';
import 'package:yoklama/features/device_request/models.dart';
import 'package:yoklama/features/teacher/attendance_matrix_repository.dart';
import 'package:yoklama/features/super_admin/all_courses_screen.dart';
import 'package:yoklama/features/super_admin/teachers_screen.dart';
import 'package:yoklama/features/teacher/course_form_screen.dart';
import 'package:yoklama/features/teacher/student_detail_screen.dart';
import 'package:yoklama/shared/async_view.dart';
import 'package:yoklama/shared/role_shell.dart';

import '../fakes.dart';
import '../helpers.dart';

/// 20 Ekim 2026 Salı 10:00 (yerel): MAT101 09:00-11:00 sürüyor, FIZ101 14:00'te.
final tuesday10 = DateTime(2026, 10, 20, 10);

Course course(int id, String code, {int students = 3}) => Course(
  id: id,
  code: code,
  name: code == 'MAT101' ? 'Matematik I' : 'Fizik I',
  absenceLimit: 2,
  sections: [
    Section(id: id * 10, name: '1', slots: [slotOf(1, 9, 11)], studentCount: students),
  ],
);

SessionSummary closedSession(int id, {int present = 2, int total = 3}) => SessionSummary(
  id: id,
  sectionId: 10,
  courseId: 1,
  courseCode: 'MAT101',
  courseName: 'Matematik I',
  sectionName: '1',
  isOpen: false,
  startedAt: tuesday10.subtract(Duration(days: 7 * id)),
  endsAt: tuesday10.subtract(Duration(days: 7 * id)),
  presentCount: present,
  totalCount: total,
);

final canDetail = StudentDetail(
  id: 5,
  firstName: 'Can',
  lastName: 'Test',
  email: 'can@ogr.uni.edu.tr',
  studentNo: '2026005',
  isActive: true,
  courses: [
    MyCourseAttendanceDetail(
      course: MyCourseAttendance(
        enrollmentId: 1,
        courseId: 2,
        courseCode: 'FIZ101',
        courseName: 'Fizik I',
        sectionId: 20,
        sectionName: '1',
        teacherName: 'Ayşe Yılmaz',
        summary: summaryOf(limit: 2, present: 1, absent: 2),
      ),
      sessions: [
        MySessionRecord(
          sessionId: 3,
          startedAt: DateTime(2026, 10, 20),
          present: false,
          manual: false,
        ),
        MySessionRecord(
          sessionId: 2,
          startedAt: DateTime(2026, 10, 13),
          present: true,
          manual: true,
        ),
        MySessionRecord(
          sessionId: 1,
          startedAt: DateTime(2026, 10, 6),
          present: false,
          manual: false,
        ),
      ],
    ),
  ],
  devices: [
    StudentDevice(
      device: const DeviceSummary(platform: 'android', model: 'Pixel 9'),
      isActive: true,
      boundAt: DateTime(2026, 9, 22),
    ),
  ],
);

void setWide(WidgetTester tester) => setScreenSize(tester, width: 1440, height: 1000);

GoRouter routerOf(WidgetTester tester) => GoRouter.of(tester.element(find.byType(Scaffold).first));

void main() {
  testWidgets('Öğretmen web paneli: sol menü, gösterge paneli, ders listesi + detay', (
    tester,
  ) async {
    setWide(tester);
    final courses = FakeCoursesRepository()
      ..courses = [course(1, 'MAT101'), course(2, 'FIZ101')]
      ..scheduleEntries = [entryOf(1, 9), entryOf(1, 14, code: 'FIZ101', courseId: 2)];
    final dashboard = FakeDashboardRepository(
      dashboard: TeacherDashboard(
        recentSessions: [closedSession(1), closedSession(2, present: 3)],
        atRisk: [
          AtRiskStudent(
            studentId: 5,
            firstName: 'Can',
            lastName: 'Test',
            courseId: 2,
            courseCode: 'FIZ101',
            sectionId: 20,
            sectionName: '1',
            summary: summaryOf(limit: 2, absent: 2),
          ),
        ],
      ),
    );
    final auth = await pumpApp(
      tester,
      courses: courses,
      overrides: [
        dashboardRepositoryProvider.overrideWithValue(dashboard),
        clockProvider.overrideWithValue(() => tuesday10),
        studentDetailRepositoryProvider.overrideWithValue(FakeStudentDetailRepository(canDetail)),
      ],
    );
    await loginAs(tester, auth, UserRole.admin);

    // Alt bar yok, sol menü var; super admin öğeleri yok
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(StaffSideNav), findsOneWidget);
    for (final label in ['Genel bakış', 'Derslerim', 'Ders programım', 'Talepler', 'Profil']) {
      expect(
        find.descendant(of: find.byType(NavigationRail), matching: find.text(label)),
        findsOneWidget,
        reason: label,
      );
    }
    expect(find.text('Kullanıcılar'), findsNothing);

    // Gösterge paneli: bugünkü dersler (şu anki derste Yoklama Al), risk, son yoklamalar
    expect(find.text('Bugünkü dersler'), findsOneWidget);
    expect(find.text('MAT101 · Matematik I'), findsOneWidget);
    expect(find.text('Sıradaki'), findsOneWidget); // FIZ101 14:00
    expect(find.widgetWithText(FilledButton, 'Yoklama Al'), findsNWidgets(2));
    expect(find.text('Can Test'), findsOneWidget);
    expect(find.textContaining('Devamsızlık hakkın kalmadı'), findsOneWidget);
    expect(find.text('Son yoklamalar'), findsOneWidget);

    // Riskli öğrenciye tıklayınca öğrenci detayı
    await tester.tap(find.text('Can Test'));
    await tester.pumpAndSettle();
    expect(find.byType(StudentDetailScreen), findsOneWidget);
    expect(find.text('FIZ101 · Fizik I'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // Derslerim: kart ızgarası → ders → solda ders ağacı, sağda detay
    await tester.tap(
      find.descendant(of: find.byType(NavigationRail), matching: find.text('Derslerim')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Matematik I'), findsOneWidget);
    await tester.tap(find.text('Matematik I'));
    await tester.pumpAndSettle();
    expect(routerOf(tester).state.uri.path, '/teacher/courses/1');
    expect(find.text('FIZ101'), findsOneWidget); // sol ağaçta diğer ders
    await tester.tap(find.text('FIZ101'));
    await tester.pumpAndSettle();
    expect(routerOf(tester).state.uri.path, '/teacher/courses/2');
  });

  testWidgets('Super admin: sistem özeti, aktif dönem yoksa "Dönem oluştur"', (tester) async {
    setWide(tester);
    final dashboard = FakeDashboardRepository(
      systemStats: const SystemStats(
        teachers: 4,
        students: 120,
        disabledAccounts: 2,
        courses: 0,
        sessionsToday: 0,
        openSessions: 0,
        pendingRequests: 1,
      ),
    );
    final auth = await pumpApp(
      tester,
      terms: FakeTermsRepository(),
      overrides: [dashboardRepositoryProvider.overrideWithValue(dashboard)],
    );
    await loginAs(tester, auth, UserRole.superAdmin);

    for (final label in ['Kullanıcılar', 'Öğretmenler', 'Dönemler']) {
      expect(
        find.descendant(of: find.byType(NavigationRail), matching: find.text(label)),
        findsOneWidget,
      );
    }
    expect(find.text('Sistem özeti'), findsOneWidget);
    expect(find.text('120'), findsOneWidget);
    expect(find.text('Bekleyen talep'), findsOneWidget);

    await tester.tap(find.text('Dönem oluştur'));
    await tester.pumpAndSettle();
    expect(routerOf(tester).state.uri.path, '/super/terms');
    expect(find.text('Yeni dönem'), findsWidgets); // boş durum + FAB
  });

  testWidgets('Şube öğrencileri tablosu: arama, riskli filtresi, sıralama', (tester) async {
    setWide(tester);
    SectionStudent student(int id, String first, String no, {int absent = 0}) => SectionStudent(
      enrollmentId: id,
      studentId: id,
      firstName: first,
      lastName: 'Öğrenci',
      email: '${first.toLowerCase()}@ogr.uni.edu.tr',
      studentNo: no,
      attendance: summaryOf(limit: 2, absent: absent, present: 3 - absent),
    );
    final courses = FakeCoursesRepository()
      ..courses = [course(1, 'MAT101')]
      ..sectionStudents = [
        student(1, 'Ali', '2026003'),
        student(2, 'Ece', '2026001', absent: 2),
        student(3, 'Can', '2026002', absent: 1),
      ];
    final auth = await pumpApp(
      tester,
      courses: courses,
      overrides: [dashboardRepositoryProvider.overrideWithValue(FakeDashboardRepository())],
    );
    await loginAs(tester, auth, UserRole.admin);
    routerOf(tester).go('/teacher/courses/1/sections/10');
    await tester.pumpAndSettle();

    List<String> names() => [
      for (final row in tester.widget<DataTable>(find.byType(DataTable)).rows)
        ((row.cells.first.child as Column).children.first as Text).data!,
    ];
    expect(names(), ['Ali Öğrenci', 'Can Öğrenci', 'Ece Öğrenci']);

    // Gelmedi'ye göre azalan
    await tester.tap(find.text('Gelmedi').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gelmedi').last);
    await tester.pumpAndSettle();
    expect(names().first, 'Ece Öğrenci');

    await tester.tap(find.text('Yalnızca riskli'));
    await tester.pumpAndSettle();
    expect(names(), ['Ece Öğrenci', 'Can Öğrenci']);

    await tester.enterText(find.byType(TextField), '2026001');
    await tester.pumpAndSettle();
    expect(names(), ['Ece Öğrenci']);

    await tester.enterText(find.byType(TextField), 'yok');
    await tester.pumpAndSettle();
    expect(find.text('Filtreye uyan öğrenci yok.'), findsOneWidget);
  });

  testWidgets('Devam tablosu: hücreye tıklayınca düzeltilir, geri alınır', (tester) async {
    setWide(tester);
    final matrix = FakeAttendanceMatrixRepository(
      AttendanceMatrix(
        title: 'MAT101',
        columns: const [
          MatrixColumn(sessionId: 1, label: '13.10.2026'),
          MatrixColumn(sessionId: 2, label: '20.10.2026'),
        ],
        rows: [
          MatrixRow(
            studentId: 5,
            studentNo: '2026001',
            name: 'Can Test',
            section: '1',
            cells: const [
              MatrixCell(recordId: 11, present: true),
              MatrixCell(recordId: 12, present: false),
            ],
            summary: summaryOf(limit: 2, present: 1, absent: 1),
          ),
        ],
      ),
    );
    final attendance = FakeAttendanceRepository()
      ..roster = const [
        RosterEntry(recordId: 12, studentId: 5, firstName: 'Can', lastName: 'Test', present: false),
      ];
    final auth = await pumpApp(
      tester,
      courses: FakeCoursesRepository()..courses = [course(1, 'MAT101')],
      attendance: attendance,
      overrides: [
        dashboardRepositoryProvider.overrideWithValue(FakeDashboardRepository()),
        attendanceMatrixRepositoryProvider.overrideWithValue(matrix),
      ],
    );
    await loginAs(tester, auth, UserRole.admin);
    routerOf(tester).go('/teacher/courses/1');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Devam tablosu'));
    await tester.pumpAndSettle();

    expect(find.text('Can Test · 2026001'), findsOneWidget);
    expect(find.text('+'), findsOneWidget);
    expect(find.text('−'), findsOneWidget);

    await tester.tap(find.text('−'));
    await tester.pumpAndSettle();
    expect(attendance.edits, [(12, true)]);
    expect(find.text('+'), findsNWidgets(2));
    expect(find.text('Can Test: Geldi olarak değiştirildi'), findsOneWidget);

    await tester.tap(find.text('Geri al'));
    await tester.pumpAndSettle();
    expect(attendance.edits, [(12, true), (12, false)]);
    expect(find.text('−'), findsOneWidget);
  });

  testWidgets('Kullanıcılar tablosu: çoklu seçim ve toplu devre dışı bırakma', (tester) async {
    setWide(tester);
    final accounts = FakeAccountsRepository()
      ..users = [
        user(2, 'Mehmet', 'Hoca', UserRole.admin),
        user(3, 'Can', 'Öğrenci', UserRole.student),
        user(4, 'Ece', 'Öğrenci', UserRole.student),
      ];
    final auth = await pumpApp(
      tester,
      overrides: [
        accountsRepositoryProvider.overrideWithValue(accounts),
        dashboardRepositoryProvider.overrideWithValue(
          FakeDashboardRepository(
            systemStats: const SystemStats(
              teachers: 1,
              students: 2,
              disabledAccounts: 0,
              courses: 0,
              sessionsToday: 0,
              openSessions: 0,
              pendingRequests: 0,
            ),
          ),
        ),
      ],
    );
    await loginAs(tester, auth, UserRole.superAdmin);
    await tester.tap(
      find.descendant(of: find.byType(NavigationRail), matching: find.text('Kullanıcılar')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DataTable), findsOneWidget);

    // Satırlar başındaki onay kutularıyla seçilir (ilki: tümünü seç)
    final boxes = find.byType(Checkbox);
    expect(boxes, findsNWidgets(4)); // tümü + 3 satır
    await tester.tap(boxes.at(2)); // Can
    await tester.tap(boxes.at(3)); // Ece
    await tester.pumpAndSettle();
    expect(find.text('2 seçili'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Hesabı devre dışı bırak'));
    await tester.pumpAndSettle();
    expect(find.text('2 hesap devre dışı bırakılsın mı?'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Hesabı devre dışı bırak'),
      ),
    );
    await tester.pumpAndSettle();
    expect(accounts.calls.where((c) => c.startsWith('active')), [
      'active:3:false',
      'active:4:false',
    ]);
    expect(find.text('2 hesap güncellendi'), findsOneWidget);
    expect(find.text('Devre dışı'), findsNWidgets(2));
    expect(find.text('2 seçili'), findsNothing);
  });

  testWidgets('Öğrenci detayı: dersler, oturum geçmişi, cihazlar, şifre sıfırlama', (tester) async {
    setWide(tester);
    final auth = await pumpApp(
      tester,
      overrides: [
        dashboardRepositoryProvider.overrideWithValue(FakeDashboardRepository()),
        studentDetailRepositoryProvider.overrideWithValue(FakeStudentDetailRepository(canDetail)),
      ],
    );
    await loginAs(tester, auth, UserRole.admin);
    unawaited(routerOf(tester).push('/teacher/students/5'));
    await tester.pumpAndSettle();

    expect(find.text('Can Test'), findsWidgets);
    expect(find.text('2026005 · can@ogr.uni.edu.tr'), findsOneWidget);
    expect(find.text('Bu dönemki dersleri'), findsOneWidget);
    expect(find.text('FIZ101 · Fizik I'), findsOneWidget);
    expect(find.text('Devamsızlık hakkın kalmadı'), findsOneWidget);
    expect(find.byType(Tooltip), findsWidgets); // oturum çipleri
    expect(find.text('Pixel 9 (Android)'), findsOneWidget);
    expect(find.text('Aktif'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Şifreyi sıfırla'), findsOneWidget);
  });

  testWidgets('Super admin: Tüm dersler ve dersi başka öğretmene devretme', (tester) async {
    setWide(tester);
    final adminCourses = FakeAdminCoursesRepository([
      AdminCourse(
        course: course(1, 'MAT101'),
        teacherId: 2,
        teacherName: 'Eski Hoca',
        teacherEmail: 'eski@uni.edu.tr',
      ),
      AdminCourse(
        course: course(2, 'FIZ101', students: 5),
        teacherId: 3,
        teacherName: 'Diğer Hoca',
        teacherEmail: 'diger@uni.edu.tr',
      ),
    ]);
    final teachers = FakeTeachersRepository()
      ..teachers.addAll([
        user(2, 'Eski', 'Hoca', UserRole.admin),
        user(3, 'Diğer', 'Hoca', UserRole.admin),
        user(4, 'Yeni', 'Hoca', UserRole.admin),
        user(5, 'Kapalı', 'Hoca', UserRole.admin, active: false),
      ]);
    final auth = await pumpApp(
      tester,
      overrides: [
        adminCoursesRepositoryProvider.overrideWithValue(adminCourses),
        teachersRepositoryProvider.overrideWithValue(teachers),
        dashboardRepositoryProvider.overrideWithValue(
          FakeDashboardRepository(
            systemStats: const SystemStats(
              teachers: 3,
              students: 8,
              disabledAccounts: 0,
              courses: 2,
              sessionsToday: 0,
              openSessions: 0,
              pendingRequests: 0,
            ),
          ),
        ),
      ],
    );
    await loginAs(tester, auth, UserRole.superAdmin);
    await tester.tap(
      find.descendant(of: find.byType(NavigationRail), matching: find.text('Tüm dersler')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AllCoursesScreen), findsOneWidget);
    expect(find.text('Eski Hoca'), findsOneWidget);
    expect(find.text('Diğer Hoca'), findsOneWidget);

    // Öğretmene göre süz
    await tester.tap(find.text('Tüm öğretmenler').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Diğer Hoca').last);
    await tester.pumpAndSettle();
    expect(find.text('MAT101'), findsNothing);
    expect(find.text('FIZ101'), findsOneWidget);
    await tester.tap(find.text('Diğer Hoca').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tüm öğretmenler').last);
    await tester.pumpAndSettle();

    // MAT101'i devret: mevcut öğretmen ve kapalı hesap listede yok
    await tester.tap(find.widgetWithText(OutlinedButton, 'Devret').first);
    await tester.pumpAndSettle();
    expect(find.text('MAT101 dersini devret'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    expect(find.text('Kapalı Hoca'), findsNothing);
    // Dersin şu anki öğretmeni seçilemez
    expect(find.widgetWithText(DropdownMenuItem<int>, 'Eski Hoca'), findsNothing);
    expect(find.widgetWithText(DropdownMenuItem<int>, 'Diğer Hoca'), findsWidgets);
    await tester.tap(find.text('Yeni Hoca').last);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Devret'),
      ),
    );
    await tester.pumpAndSettle();
    expect(adminCourses.transfers, [(1, 4)]);
    expect(find.text('MAT101 dersi Yeni Hoca adlı öğretmene devredildi'), findsOneWidget);
    expect(find.text('Yeni Hoca'), findsOneWidget);
    expect(find.text('Eski Hoca'), findsNothing);
  });

  group('QR ekranı', () {
    late FakeAttendanceRepository repo;
    final t0 = DateTime.fromMillisecondsSinceEpoch(1700000005500, isUtc: true);

    Future<void> openQr(WidgetTester tester) async {
      setWide(tester);
      final feed = StreamController<Map<String, dynamic>>.broadcast();
      addTearDown(feed.close);
      repo = FakeAttendanceRepository()
        ..detail = sessionDetail(serverTime: t0)
        ..roster = const [
          RosterEntry(studentId: 5, firstName: 'Can', lastName: 'Test', studentNo: '2026001'),
          RosterEntry(studentId: 6, firstName: 'Ece', lastName: 'Test'),
        ];
      final auth = await pumpApp(
        tester,
        attendance: repo,
        overrides: [
          clockProvider.overrideWithValue(() => t0),
          sessionFeedProvider.overrideWithValue((_) => feed.stream),
          dashboardRepositoryProvider.overrideWithValue(FakeDashboardRepository()),
        ],
      );
      await loginAs(tester, auth, UserRole.admin);
      unawaited(routerOf(tester).push('/teacher/sessions/7'));
      await tester.pumpAndSettle();
    }

    testWidgets('Katılmayanlar elle "Geldi" işaretlenir', (tester) async {
      await openQr(tester);
      expect(find.text('Katılanlar (0)'), findsOneWidget);
      await tester.tap(find.text('Katılmayanlar (2)'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Geldi işaretle').first);
      await tester.pumpAndSettle();
      expect(repo.marked, [5]);
      expect(find.text('Katılmayanlar (1)'), findsOneWidget);
      expect(find.text('Katılanlar (1)'), findsOneWidget);
      expect(find.text('1 / 3 katıldı'), findsOneWidget);
    });

    testWidgets('Süre uzatma: menü ve "+" kısayolu', (tester) async {
      await openQr(tester);
      expect(find.text('10:00 kaldı'), findsOneWidget);
      expect(find.textContaining('Kısayollar'), findsOneWidget);

      await tester.tap(find.byTooltip('Süreyi uzat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('+10 dk'));
      await tester.pumpAndSettle();
      expect(repo.extended, [(7, 10)]);
      expect(find.text('20:00 kaldı'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.numpadAdd);
      await tester.pumpAndSettle();
      expect(repo.extended, [(7, 10), (7, 5)]);
      expect(find.text('25:00 kaldı'), findsOneWidget);
      expect(find.text('Süre 5 dakika uzatıldı'), findsOneWidget);
    });
  });

  testWidgets('Yüklenirken iskelet; boş durumda asıl işe giden düğme', (tester) async {
    final pending = Completer<List<Course>>();
    final courses = _SlowCourses(pending);
    final auth = await pumpApp(tester, courses: courses);
    // İskelet sürekli nabız attığı için pumpAndSettle beklemez: girişi adım adım yap
    auth.loginResult = testUser(UserRole.admin);
    await tester.enterText(find.byType(TextFormField).at(0), 'ayse@uni.edu.tr');
    await tester.enterText(find.byType(TextFormField).at(1), 'sifre1234');
    await tester.tap(find.widgetWithText(FilledButton, 'Giriş Yap'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(SkeletonCards), findsOneWidget); // telefon ana sayfası, yükleniyor

    pending.complete([]);
    await tester.pumpAndSettle();
    expect(find.byType(SkeletonCards), findsNothing);
    expect(find.text('Henüz dersin yok. İlk dersini ekleyerek başla.'), findsOneWidget);
    await tester.tap(
      find.descendant(of: find.byType(EmptyState), matching: find.text('Yeni ders')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CourseFormScreen), findsOneWidget);
  });

  testWidgets('Telefonda öğretmen: alt bar kalır, sol menü yok', (tester) async {
    setScreenSize(tester);
    final auth = await pumpApp(tester);
    await loginAs(tester, auth, UserRole.admin);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(StaffSideNav), findsNothing);
  });
}

class _SlowCourses extends FakeCoursesRepository {
  _SlowCourses(this.pending);

  final Completer<List<Course>> pending;

  @override
  Future<List<Course>> list({int? termId, bool includeArchived = false}) => pending.future;
}
