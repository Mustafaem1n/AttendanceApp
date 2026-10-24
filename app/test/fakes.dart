import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:yoklama/core/api_error.dart';
import 'package:yoklama/core/device_identity.dart';
import 'package:yoklama/core/push/push_repository.dart';
import 'package:yoklama/core/push/push_service.dart';
import 'package:yoklama/core/shortcuts.dart';
import 'package:yoklama/core/feedback.dart';
import 'package:yoklama/features/absence/models.dart';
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
    required SectionInput section,
  }) async {
    if (failWith != null) throw failWith!;
    created.add({
      'code': code,
      'name': name,
      'absence_limit': absenceLimit,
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
