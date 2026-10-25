import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:yoklama/core/api_error.dart';
import 'package:yoklama/core/device_identity.dart';
import 'package:yoklama/core/push/push_repository.dart';
import 'package:yoklama/core/push/push_service.dart';
import 'package:yoklama/core/reminders.dart';
import 'package:yoklama/features/notifications/notifications_repository.dart';
import 'package:yoklama/l10n/app_localizations.dart';
import 'package:yoklama/core/shortcuts.dart';
import 'package:yoklama/core/feedback.dart';
import 'package:yoklama/features/absence/models.dart';
import 'package:yoklama/features/accounts/accounts_repository.dart';
import 'package:yoklama/features/dashboard/dashboard_repository.dart';
import 'package:yoklama/features/teacher/attendance_matrix_repository.dart';
import 'package:yoklama/features/attendance/attendance_repository.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:yoklama/core/token_store.dart';
import 'package:yoklama/features/auth/user.dart';
import 'package:yoklama/features/device_request/models.dart';
import 'package:yoklama/features/profile/profile_repository.dart';
import 'package:yoklama/features/attendance/models.dart';
import 'package:yoklama/features/courses/models.dart';
import 'package:yoklama/features/courses/terms_repository.dart';
import 'package:yoklama/features/student/student_repository.dart';
import 'package:yoklama/features/teacher/courses_repository.dart';
import 'package:yoklama/features/super_admin/all_courses_screen.dart';
import 'package:yoklama/features/super_admin/teachers_screen.dart';
import 'package:yoklama/features/teacher/student_detail_screen.dart';

final testTerm = Term(
  id: 1,
  name: '2026-2027 Güz',
  startDate: DateTime(2026, 9, 21),
  endDate: DateTime(2027, 1, 15),
  isActive: true,
);

Slot slotOf(int weekday, int startHour, int endHour) => Slot(
  weekday: weekday,
  start: TimeOfDay(hour: startHour, minute: 0),
  end: TimeOfDay(hour: endHour, minute: 0),
);

ScheduleEntry entryOf(int weekday, int startHour, {String code = 'MAT101', int courseId = 1}) =>
    ScheduleEntry(
      slot: slotOf(weekday, startHour, startHour + 2),
      courseId: courseId,
      courseCode: code,
      courseName: 'Matematik I',
      sectionId: courseId * 10,
      sectionName: '1',
      classroom: 'B-204',
      teacherName: 'Mehmet Hoca',
    );

class FakeTermsRepository extends TermsRepository {
  FakeTermsRepository({this.activeTerm}) : super(Dio());

  Term? activeTerm;

  @override
  Future<Term?> active() async => activeTerm;

  /// Boşsa yalnızca aktif dönem listelenir.
  List<Term> terms = [];
  ApiException? failWith;
  final saved = <String>[];

  @override
  Future<List<Term>> list() async => terms.isEmpty ? [?activeTerm] : terms;

  @override
  Future<Term> create(String name, DateTime start, DateTime end, {required bool active}) async {
    if (failWith != null) throw failWith!;
    saved.add('create:$name:${_day(start)}:${_day(end)}:$active');
    final term = Term(id: 99, name: name, startDate: start, endDate: end, isActive: active);
    terms = [...await list(), term];
    return term;
  }

  @override
  Future<Term> update(
    int id,
    String name,
    DateTime start,
    DateTime end, {
    required bool active,
  }) async {
    saved.add('update:$id:$name:${_day(start)}:${_day(end)}:$active');
    final term = Term(id: id, name: name, startDate: start, endDate: end, isActive: active);
    terms = [for (final t in await list()) t.id == id ? term : t];
    return term;
  }

  static String _day(DateTime d) => '${d.year}-${d.month}-${d.day}';
}

class FakeCoursesRepository extends CoursesRepository {
  FakeCoursesRepository() : super(Dio());

  List<ScheduleEntry> scheduleEntries = [];
  List<Course> courses = [];
  List<SectionStudent> sectionStudents = [];
  ApiException? failWith;
  final created = <Map<String, dynamic>>[];

  @override
  Future<List<ScheduleEntry>> schedule() async => scheduleEntries;

  @override
  Future<List<SectionStudent>> students(int sectionId) async => sectionStudents;

  @override
  Future<List<Course>> list({int? termId, bool includeArchived = false}) async => courses;

  @override
  Future<Course> get(int id) async => courses.firstWhere((c) => c.id == id);

  @override
  Future<Course> create({
    required String code,
    required String name,
    int? absenceLimit,
    bool qrAutoEnroll = true,
    required SectionInput section,
  }) async {
    if (failWith != null) throw failWith!;
    created.add({
      'code': code,
      'name': name,
      'absence_limit': absenceLimit,
      'qr_auto_enroll': qrAutoEnroll,
      'section': section.toJson(),
    });
    final course = Course(
      id: 1,
      code: code,
      name: name,
      absenceLimit: absenceLimit,
      sections: [Section(id: 10, name: section.name, slots: section.slots)],
    );
    courses = [course];
    return course;
  }

  final updated = <Map<String, dynamic>>[];

  @override
  Future<Course> update(
    int id, {
    required String code,
    required String name,
    int? absenceLimit,
    bool qrAutoEnroll = true,
  }) async {
    updated.add({'code': code, 'name': name, 'qr_auto_enroll': qrAutoEnroll});
    final old = courses.firstWhere((c) => c.id == id);
    final course = Course(
      id: id,
      code: code,
      name: name,
      absenceLimit: absenceLimit,
      qrAutoEnroll: qrAutoEnroll,
      sections: old.sections,
    );
    courses = [for (final c in courses) c.id == id ? course : c];
    return course;
  }
}

class FakeStudentRepository extends StudentRepository {
  FakeStudentRepository() : super(Dio());

  List<ScheduleEntry> scheduleEntries = [];
  List<SearchResult> searchResults = [];
  List<Enrollment> enrollmentList = [];
  final searches = <String>[];
  final enrolled = <int>[];
  final left = <int>[];

  @override
  Future<List<ScheduleEntry>> schedule() async => scheduleEntries;

  List<AttendanceHistoryItem> historyItems = [];

  @override
  Future<List<AttendanceHistoryItem>> attendanceHistory() async => historyItems;

  @override
  Future<List<SearchResult>> search(String code) async {
    searches.add(code);
    return searchResults.where((r) => r.code.startsWith(code)).toList();
  }

  @override
  Future<Enrollment> enroll(int sectionId) async {
    enrolled.add(sectionId);
    final course = searchResults.firstWhere((r) => r.sections.any((s) => s.id == sectionId));
    final section = course.sections.firstWhere((s) => s.id == sectionId);
    final enrollment = Enrollment(
      id: 100 + sectionId,
      courseId: course.courseId,
      courseCode: course.code,
      courseName: course.name,
      teacherName: course.teacherName,
      absenceLimit: 4,
      section: section,
      enrolledAt: DateTime(2026, 10, 1),
    );
    enrollmentList = [...enrollmentList, enrollment];
    searchResults = [
      for (final r in searchResults)
        r.courseId == course.courseId
            ? SearchResult(
                courseId: r.courseId,
                code: r.code,
                name: r.name,
                teacherName: r.teacherName,
                enrolledSectionId: sectionId,
                sections: [
                  for (final s in r.sections)
                    Section(
                      id: s.id,
                      name: s.name,
                      classroom: s.classroom,
                      slots: s.slots,
                      isEnrolled: s.id == sectionId,
                    ),
                ],
              )
            : r,
    ];
    return enrollment;
  }

  @override
  Future<void> leave(int enrollmentId) async {
    left.add(enrollmentId);
    enrollmentList = enrollmentList.where((e) => e.id != enrollmentId).toList();
  }

  @override
  Future<List<Enrollment>> enrollments() async => enrollmentList;

  AbsenceSummary summaryFor(int courseId) => summaries[courseId] ?? summaryOf();
  final summaries = <int, AbsenceSummary>{};
  List<MySessionRecord> history = [];

  @override
  Future<List<MyCourseAttendance>> attendance() async => [
    for (final e in enrollmentList)
      MyCourseAttendance(
        enrollmentId: e.id,
        courseId: e.courseId,
        courseCode: e.courseCode,
        courseName: e.courseName,
        sectionId: e.section.id,
        sectionName: e.section.name,
        teacherName: e.teacherName,
        summary: summaryFor(e.courseId),
      ),
  ];

  @override
  Future<MyCourseAttendanceDetail> courseAttendance(int courseId) async => MyCourseAttendanceDetail(
    course: (await attendance()).firstWhere((c) => c.courseId == courseId),
    sessions: history,
  );
}

/// Backend'deki `absence.summarize` ile aynı kurallar.
AbsenceSummary summaryOf({int? limit = 4, int present = 0, int absent = 0}) {
  if (limit == null) {
    return AbsenceSummary(heldSessions: present + absent, present: present, absent: absent);
  }
  final ratio = limit == 0 ? (absent > 0 ? 1.0 : 0.0) : absent / limit;
  return AbsenceSummary(
    heldSessions: present + absent,
    present: present,
    absent: absent,
    absenceLimit: limit,
    remaining: limit - absent,
    level: ratio >= 1
        ? AbsenceLevel.red
        : ratio >= 0.5
        ? AbsenceLevel.yellow
        : AbsenceLevel.green,
  );
}

// --- Yoklama -----------------------------------------------------------------------

/// Backend testleriyle aynı secret: bytes(range(32)).
final testSecret = base64Url.encode(List<int>.generate(32, (i) => i));

SessionDetail sessionDetail({
  int id = 7,
  required DateTime serverTime,
  Duration duration = const Duration(minutes: 10),
  bool open = true,
  int present = 0,
  int total = 3,
  List<Participant> participants = const [],
}) => SessionDetail(
  summary: SessionSummary(
    id: id,
    sectionId: 10,
    courseCode: 'MAT101',
    courseName: 'Matematik I',
    sectionName: '1',
    isOpen: open,
    startedAt: serverTime,
    endsAt: serverTime.add(duration),
    presentCount: present,
    totalCount: total,
  ),
  participants: participants,
  serverTime: serverTime,
  secret: open ? testSecret : null,
);

class FakeAttendanceRepository extends AttendanceRepository {
  FakeAttendanceRepository() : super(Dio());

  SuggestResult suggestResult = const SuggestResult(matches: [], openSessions: []);
  SessionDetail? detail;
  ActiveSession? active;
  Object Function(String payload)? onScan;
  final started = <(int, int)>[];
  final closed = <int>[];
  final scanned = <String>[];

  @override
  Future<SuggestResult> suggest() async => suggestResult;

  @override
  Future<SessionDetail> start(int sectionId, int durationMin) async {
    started.add((sectionId, durationMin));
    return detail!;
  }

  @override
  Future<SessionDetail> get(int id) async => detail!;

  @override
  Future<SessionDetail> close(int id) async {
    closed.add(id);
    final d = detail!;
    detail = SessionDetail(
      summary: SessionSummary(
        id: d.summary.id,
        sectionId: d.summary.sectionId,
        courseCode: d.summary.courseCode,
        courseName: d.summary.courseName,
        sectionName: d.summary.sectionName,
        isOpen: false,
        startedAt: d.summary.startedAt,
        endsAt: d.summary.endsAt,
        presentCount: d.summary.presentCount,
        totalCount: d.summary.totalCount,
      ),
      participants: d.participants,
      serverTime: d.serverTime,
    );
    return detail!;
  }

  @override
  Future<ScanResult> scan(String payload) async {
    scanned.add(payload);
    final result =
        onScan?.call(payload) ??
        const ScanResult(courseCode: 'MAT101', courseName: 'Matematik I', sectionName: '1');
    if (result is ApiException) throw result;
    return result as ScanResult;
  }

  @override
  Future<ActiveSession?> activeSession() async => active;

  List<SessionSummary> sessions = [];
  List<RosterEntry> roster = [];
  final edits = <(int, bool)>[];

  @override
  Future<List<SessionSummary>> sectionSessions(int sectionId) async => sessions;

  @override
  Future<List<RosterEntry>> records(int sessionId) async => roster;

  final extended = <(int, int)>[];
  final marked = <int>[];

  @override
  Future<SessionDetail> extend(int id, int minutes) async {
    extended.add((id, minutes));
    final d = detail!;
    detail = SessionDetail(
      summary: SessionSummary(
        id: d.summary.id,
        sectionId: d.summary.sectionId,
        courseCode: d.summary.courseCode,
        courseName: d.summary.courseName,
        sectionName: d.summary.sectionName,
        isOpen: d.summary.isOpen,
        startedAt: d.summary.startedAt,
        endsAt: d.summary.endsAt.add(Duration(minutes: minutes)),
        presentCount: d.summary.presentCount,
        totalCount: d.summary.totalCount,
      ),
      participants: d.participants,
      serverTime: d.serverTime,
      secret: d.secret,
    );
    return detail!;
  }

  @override
  Future<Participant> markPresent(int sessionId, int studentId) async {
    marked.add(studentId);
    final r = roster.firstWhere((e) => e.studentId == studentId);
    return Participant(
      studentId: r.studentId,
      firstName: r.firstName,
      lastName: r.lastName,
      studentNo: r.studentNo,
      scannedAt: DateTime.utc(2026),
    );
  }

  @override
  Future<RosterEntry> setPresent(int recordId, {required bool present}) async {
    edits.add((recordId, present));
    roster = [
      for (final r in roster)
        r.recordId == recordId
            ? RosterEntry(
                recordId: r.recordId,
                studentId: r.studentId,
                firstName: r.firstName,
                lastName: r.lastName,
                studentNo: r.studentNo,
                present: present,
                manual: true,
                editedByName: 'Mehmet Hoca',
              )
            : r,
    ];
    return roster.firstWhere((r) => r.recordId == recordId);
  }
}

class SilentFeedback extends ScanFeedback {
  final events = <String>[];

  @override
  Future<void> success() async => events.add('success');

  @override
  Future<void> failure() async => events.add('failure');

  @override
  Future<void> dispose() async {}
}

// --- Profil -------------------------------------------------------------------------

class FakeProfileRepository extends ProfileRepository {
  FakeProfileRepository() : super(Dio(), TokenStore(const FlutterSecureStorage()));

  MyDeviceRequest? transfer;
  final calls = <String>[];
  ApiException? failWith;

  @override
  Future<void> changePassword(String current, String next) async {
    if (failWith != null) throw failWith!;
    calls.add('password:$current>$next');
  }

  @override
  Future<AppUser> changeEmail(String current, String email) async {
    if (failWith != null) throw failWith!;
    calls.add('email:$email');
    return AppUser(
      id: 1,
      role: UserRole.student,
      firstName: 'Ayşe',
      lastName: 'Yılmaz',
      email: email,
      studentNo: '20261234',
    );
  }

  @override
  Future<MyDeviceRequest> requestTransfer(String message) async {
    calls.add('transfer:$message');
    return transfer = MyDeviceRequest(
      id: 1,
      kind: DeviceRequestKind.transfer,
      status: DeviceRequestStatus.pending,
      message: message,
      createdAt: DateTime(2026, 10, 21),
    );
  }

  @override
  Future<MyDeviceRequest?> myTransfer() async => transfer;
}

// --- Bildirim ve kısayol ------------------------------------------------------------

class FakePushService implements PushService {
  NotificationOpened? onOpened;
  String? token = 'fid-test-0001';
  final refresh = StreamController<String>.broadcast();
  int enabled = 0;

  @override
  Future<void> init(NotificationOpened onOpened) async => this.onOpened = onOpened;

  @override
  Future<String?> enable() async {
    enabled++;
    return token;
  }

  @override
  Future<String?> currentToken() async => token;

  @override
  Stream<String> get tokenRefresh => refresh.stream;
}

class FakePushRepository extends PushRepository {
  FakePushRepository() : super(Dio(), testIdentityForFakes);

  final registered = <(String, String)>[];

  @override
  Future<void> register(String token, String languageCode) async =>
      registered.add((token, languageCode));
}

class FakeShortcuts implements ShortcutService {
  void Function(String type)? onAction;
  String? shown;

  @override
  Future<void> init(void Function(String type) onAction) async => this.onAction = onAction;

  @override
  Future<void> showScan(String title) async => shown = title;

  @override
  Future<void> clear() async => shown = null;
}

const testIdentityForFakes = DeviceIdentity(
  installId: 'install-test-0001',
  hardwareId: 'hw-test',
  platform: 'android',
  model: 'Test Phone',
);

// --- Hesap yönetimi / web paneli ----------------------------------------------------

class FakeAccountsRepository extends AccountsRepository {
  FakeAccountsRepository() : super(Dio());

  List<AppUser> users = [];
  final calls = <String>[];
  ApiException? failWith;

  @override
  Future<String> resetPassword(int userId) async {
    if (failWith != null) throw failWith!;
    calls.add('reset:$userId');
    return 'k7mp-2xqa-9wtc';
  }

  @override
  Future<List<AppUser>> search(
    String query, {
    UserRole? role,
    int offset = 0,
    int limit = 50,
  }) async {
    calls.add('search:$query:${role?.value}');
    final q = query.toLowerCase();
    return [
      for (final u in users)
        if ((role == null || u.role == role) &&
            ('${u.fullName} ${u.email} ${u.studentNo}'.toLowerCase().contains(q)))
          u,
    ];
  }

  @override
  Future<void> deleteStudent(int userId) async {
    calls.add('delete:$userId');
    users = [
      for (final u in users)
        if (u.id != userId) u,
    ];
  }

  @override
  Future<AppUser> setActive(int userId, {required bool active}) async {
    calls.add('active:$userId:$active');
    users = [
      for (final u in users)
        u.id == userId
            ? AppUser(
                id: u.id,
                role: u.role,
                firstName: u.firstName,
                lastName: u.lastName,
                email: u.email,
                studentNo: u.studentNo,
                isActive: active,
              )
            : u,
    ];
    return users.firstWhere((u) => u.id == userId);
  }
}

AppUser user(int id, String first, String last, UserRole role, {bool active = true}) => AppUser(
  id: id,
  role: role,
  firstName: first,
  lastName: last,
  email: '${first.toLowerCase()}@uni.edu.tr',
  studentNo: role == UserRole.student ? '2026000$id' : null,
  isActive: active,
);

class FakeDashboardRepository extends DashboardRepository {
  FakeDashboardRepository({this.dashboard = const TeacherDashboard(), this.systemStats})
    : super(Dio());

  TeacherDashboard dashboard;
  SystemStats? systemStats;

  @override
  Future<TeacherDashboard> teacher() async => dashboard;

  @override
  Future<SystemStats> stats() async => systemStats!;
}

class FakeAttendanceMatrixRepository extends AttendanceMatrixRepository {
  FakeAttendanceMatrixRepository(this.matrix) : super(Dio());

  AttendanceMatrix matrix;
  final requests = <(int, int?)>[];

  @override
  Future<AttendanceMatrix> get(int courseId, {int? sectionId}) async {
    requests.add((courseId, sectionId));
    return matrix;
  }
}

class FakeTeachersRepository extends TeachersRepository {
  FakeTeachersRepository() : super(Dio());

  final teachers = <AppUser>[];
  ApiException? failWith;

  @override
  Future<List<AppUser>> list() async => List.of(teachers);

  @override
  Future<AppUser> create({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  }) async {
    if (failWith != null) throw failWith!;
    final user = AppUser(
      id: teachers.length + 10,
      role: UserRole.admin,
      firstName: firstName,
      lastName: lastName,
      email: email,
    );
    teachers.add(user);
    return user;
  }
}

class FakeAdminCoursesRepository extends AdminCoursesRepository {
  FakeAdminCoursesRepository(this.courses) : super(Dio());

  List<AdminCourse> courses;
  final transfers = <(int, int)>[];

  @override
  Future<List<AdminCourse>> list({String query = '', int? teacherId}) async => [
    for (final c in courses)
      if ((teacherId == null || c.teacherId == teacherId) &&
          '${c.course.code} ${c.course.name}'.toLowerCase().contains(query.toLowerCase()))
        c,
  ];

  @override
  Future<AdminCourse> transfer(int courseId, int teacherId) async {
    transfers.add((courseId, teacherId));
    final old = courses.firstWhere((c) => c.course.id == courseId);
    final moved = AdminCourse(
      course: old.course,
      teacherId: teacherId,
      teacherName: 'Yeni Hoca',
      teacherEmail: 'yeni@uni.edu.tr',
    );
    courses = [for (final c in courses) c.course.id == courseId ? moved : c];
    return moved;
  }
}

class FakeStudentDetailRepository extends StudentDetailRepository {
  FakeStudentDetailRepository(this.detail) : super(Dio());

  StudentDetail detail;

  @override
  Future<StudentDetail> get(int studentId) async => detail;
}

class FakeReminderService implements ReminderService {
  bool permission = true;
  final calls = <String>[];
  List<ScheduleEntry> scheduled = [];

  @override
  Future<void> init(NotificationOpened onOpened) async => calls.add('init');

  @override
  Future<bool> requestPermission() async {
    calls.add('permission');
    return permission;
  }

  @override
  Future<void> schedule(List<ScheduleEntry> entries, AppLocalizations l10n) async {
    calls.add('schedule:${entries.length}');
    scheduled = entries;
  }

  @override
  Future<void> cancelAll() async {
    calls.add('cancel');
    scheduled = [];
  }
}

class FakeNotificationsRepository extends NotificationsRepository {
  FakeNotificationsRepository([this.items = const []]) : super(Dio());

  List<InboxItem> items;

  @override
  Future<List<InboxItem>> inbox() async => items;
}
