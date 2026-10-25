import '../courses/models.dart';

DateTime _date(Object? v) => DateTime.parse(v! as String);
DateTime? _dateOrNull(Object? v) => v == null ? null : _date(v);

class SessionCandidate {
  const SessionCandidate({
    required this.sectionId,
    required this.courseId,
    required this.courseCode,
    required this.courseName,
    required this.slot,
    this.sectionName,
    this.classroom,
  });

  final int sectionId;
  final int courseId;
  final String courseCode;
  final String courseName;
  final String? sectionName;
  final String? classroom;
  final Slot? slot;

  factory SessionCandidate.fromJson(Map<String, dynamic> json) => SessionCandidate(
    sectionId: json['section_id'] as int,
    courseId: json['course_id'] as int,
    courseCode: json['course_code'] as String,
    courseName: json['course_name'] as String,
    sectionName: json['section_name'] as String?,
    classroom: json['classroom'] as String?,
    slot: Slot(
      id: json['slot_id'] as int,
      weekday: json['weekday'] as int,
      start: parseTime(json['start_time'] as String),
      end: parseTime(json['end_time'] as String),
    ),
  );

  /// Eşleşme dışındaki bir şubenin elle seçilmesi.
  factory SessionCandidate.fromSection(Course course, Section section) => SessionCandidate(
    sectionId: section.id,
    courseId: course.id,
    courseCode: course.code,
    courseName: course.name,
    sectionName: section.name,
    classroom: section.classroom,
    slot: null,
  );
}

class Participant {
  const Participant({
    required this.studentId,
    required this.firstName,
    required this.lastName,
    this.studentNo,
    this.scannedAt,
  });

  final int studentId;
  final String firstName;
  final String lastName;
  final String? studentNo;
  final DateTime? scannedAt;

  String get fullName => '$firstName $lastName';

  factory Participant.fromJson(Map<String, dynamic> json) => Participant(
    studentId: json['student_id'] as int,
    firstName: json['first_name'] as String,
    lastName: json['last_name'] as String,
    studentNo: json['student_no'] as String?,
    scannedAt: _dateOrNull(json['scanned_at']),
  );
}

class SessionSummary {
  const SessionSummary({
    required this.id,
    required this.sectionId,
    required this.courseCode,
    required this.courseName,
    required this.isOpen,
    required this.startedAt,
    required this.endsAt,
    required this.presentCount,
    required this.totalCount,
    this.sectionName,
    this.closedAt,
    this.courseId,
  });

  final int id;
  final int sectionId;

  /// Oturum detayına gitmek için (sunucu her zaman gönderir; eski testler vermeyebilir).
  final int? courseId;
  final String courseCode;
  final String courseName;
  final String? sectionName;
  final bool isOpen;
  final DateTime startedAt;
  final DateTime endsAt;
  final DateTime? closedAt;
  final int presentCount;
  final int totalCount;

  factory SessionSummary.fromJson(Map<String, dynamic> json) => SessionSummary(
    id: json['id'] as int,
    sectionId: json['section_id'] as int,
    courseId: json['course_id'] as int?,
    courseCode: json['course_code'] as String,
    courseName: json['course_name'] as String,
    sectionName: json['section_name'] as String?,
    isOpen: json['status'] == 'open',
    startedAt: _date(json['started_at']),
    endsAt: _date(json['ends_at']),
    closedAt: _dateOrNull(json['closed_at']),
    presentCount: json['present_count'] as int,
    totalCount: json['total_count'] as int,
  );
}

class SessionDetail {
  const SessionDetail({
    required this.summary,
    required this.participants,
    required this.serverTime,
    this.secret,
  });

  final SessionSummary summary;
  final List<Participant> participants;
  final DateTime serverTime;

  /// base64url; yalnızca açık oturumda.
  final String? secret;

  factory SessionDetail.fromJson(Map<String, dynamic> json) => SessionDetail(
    summary: SessionSummary.fromJson(json),
    participants: [
      for (final p in json['participants'] as List<dynamic>)
        Participant.fromJson(p as Map<String, dynamic>),
    ],
    serverTime: _date(json['server_time']),
    secret: json['session_secret'] as String?,
  );
}

class SuggestResult {
  const SuggestResult({required this.matches, required this.openSessions});

  final List<SessionCandidate> matches;
  final List<SessionSummary> openSessions;

  factory SuggestResult.fromJson(Map<String, dynamic> json) => SuggestResult(
    matches: [
      for (final m in json['matches'] as List<dynamic>)
        SessionCandidate.fromJson(m as Map<String, dynamic>),
    ],
    openSessions: [
      for (final s in json['open_sessions'] as List<dynamic>)
        SessionSummary.fromJson(s as Map<String, dynamic>),
    ],
  );
}

class ScanResult {
  const ScanResult({
    required this.courseCode,
    required this.courseName,
    this.sectionName,
    this.enrolled = false,
    this.backfilledAbsences = 0,
  });

  final String courseCode;
  final String courseName;
  final String? sectionName;

  /// QR ile derse yeni kaydedildi; geçmiş oturumlar için yazılan "Gelmedi" sayısı.
  final bool enrolled;
  final int backfilledAbsences;

  factory ScanResult.fromJson(Map<String, dynamic> json) => ScanResult(
    courseCode: json['course_code'] as String,
    courseName: json['course_name'] as String,
    sectionName: json['section_name'] as String?,
    enrolled: json['enrolled'] as bool? ?? false,
    backfilledAbsences: json['backfilled_absences'] as int? ?? 0,
  );
}

class ActiveSession {
  const ActiveSession({
    required this.sessionId,
    required this.courseCode,
    required this.courseName,
    required this.endsAt,
    required this.alreadyMarked,
    this.sectionName,
  });

  final int sessionId;
  final String courseCode;
  final String courseName;
  final String? sectionName;
  final DateTime endsAt;
  final bool alreadyMarked;

  factory ActiveSession.fromJson(Map<String, dynamic> json) => ActiveSession(
    sessionId: json['session_id'] as int,
    courseCode: json['course_code'] as String,
    courseName: json['course_name'] as String,
    sectionName: json['section_name'] as String?,
    endsAt: _date(json['ends_at']),
    alreadyMarked: json['already_marked'] as bool,
  );
}
