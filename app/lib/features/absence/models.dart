/// FR-81 bar rengi.
enum AbsenceLevel {
  green,
  yellow,
  red;

  static AbsenceLevel parse(String v) => values.byName(v);
}

/// Öğretmen yoklama açtıkça kümülatif artar: her oturum 1 sayılır (FR-80).
class AbsenceSummary {
  const AbsenceSummary({
    required this.heldSessions,
    required this.present,
    required this.absent,
    this.absenceLimit,
    this.remaining,
    this.level,
  });

  final int heldSessions;
  final int present;
  final int absent;

  /// Dersin devamsızlık hakkı; `null` = sınır yok.
  final int? absenceLimit;

  /// Kalan hak; sınır aşıldıysa negatif, sınır yoksa `null`.
  final int? remaining;

  /// Sınır yoksa renk de yoktur.
  final AbsenceLevel? level;

  bool get hasLimit => absenceLimit != null;

  /// Barın doluluk oranı (0–1); sınır yoksa `null`.
  double? get usage => switch (absenceLimit) {
    null => null,
    0 => absent > 0 ? 1 : 0,
    final limit => (absent / limit).clamp(0, 1).toDouble(),
  };

  factory AbsenceSummary.fromJson(Map<String, dynamic> json) => AbsenceSummary(
    heldSessions: json['held_sessions'] as int,
    present: json['present'] as int,
    absent: json['absent'] as int,
    absenceLimit: json['absence_limit'] as int?,
    remaining: json['remaining'] as int?,
    level: json['level'] == null ? null : AbsenceLevel.parse(json['level'] as String),
  );
}

class MyCourseAttendance {
  const MyCourseAttendance({
    required this.enrollmentId,
    required this.courseId,
    required this.courseCode,
    required this.courseName,
    required this.sectionId,
    required this.teacherName,
    required this.summary,
    this.sectionName,
  });

  final int enrollmentId;
  final int courseId;
  final String courseCode;
  final String courseName;
  final int sectionId;
  final String? sectionName;
  final String teacherName;
  final AbsenceSummary summary;

  factory MyCourseAttendance.fromJson(Map<String, dynamic> json) => MyCourseAttendance(
    enrollmentId: json['enrollment_id'] as int,
    courseId: json['course_id'] as int,
    courseCode: json['course_code'] as String,
    courseName: json['course_name'] as String,
    sectionId: json['section_id'] as int,
    sectionName: json['section_name'] as String?,
    teacherName: json['teacher_name'] as String,
    summary: AbsenceSummary.fromJson(json['summary'] as Map<String, dynamic>),
  );
}

class MySessionRecord {
  const MySessionRecord({
    required this.sessionId,
    required this.startedAt,
    required this.present,
    required this.manual,
  });

  final int sessionId;
  final DateTime startedAt;
  final bool present;

  /// Öğretmen elle değiştirdi.
  final bool manual;

  factory MySessionRecord.fromJson(Map<String, dynamic> json) => MySessionRecord(
    sessionId: json['session_id'] as int,
    startedAt: DateTime.parse(json['started_at'] as String),
    present: json['status'] == 'present',
    manual: json['source'] == 'manual',
  );
}

class MyCourseAttendanceDetail {
  const MyCourseAttendanceDetail({required this.course, required this.sessions});

  final MyCourseAttendance course;
  final List<MySessionRecord> sessions;

  factory MyCourseAttendanceDetail.fromJson(Map<String, dynamic> json) => MyCourseAttendanceDetail(
    course: MyCourseAttendance.fromJson(json),
    sessions: [
      for (final s in json['sessions'] as List<dynamic>)
        MySessionRecord.fromJson(s as Map<String, dynamic>),
    ],
  );
}

/// Oturum Detayı ekranındaki satır. Açık oturumda okutmamış öğrencinin kaydı yoktur.
class RosterEntry {
  const RosterEntry({
    required this.studentId,
    required this.firstName,
    required this.lastName,
    this.recordId,
    this.studentNo,
    this.present,
    this.manual = false,
    this.scannedAt,
    this.editedAt,
    this.editedByName,
  });

  final int? recordId;
  final int studentId;
  final String firstName;
  final String lastName;
  final String? studentNo;

  /// `null` = henüz kayıt yok.
  final bool? present;
  final bool manual;
  final DateTime? scannedAt;
  final DateTime? editedAt;
  final String? editedByName;

  String get fullName => '$firstName $lastName';

  factory RosterEntry.fromJson(Map<String, dynamic> json) {
    final s = json['student'] as Map<String, dynamic>;
    final status = json['status'] as String?;
    return RosterEntry(
      recordId: json['record_id'] as int?,
      studentId: s['id'] as int,
      firstName: s['first_name'] as String,
      lastName: s['last_name'] as String,
      studentNo: s['student_no'] as String?,
      present: status == null ? null : status == 'present',
      manual: json['source'] == 'manual',
      scannedAt: json['scanned_at'] == null ? null : DateTime.parse(json['scanned_at'] as String),
      editedAt: json['edited_at'] == null ? null : DateTime.parse(json['edited_at'] as String),
      editedByName: json['edited_by_name'] as String?,
    );
  }
}

/// Öğrencinin aktif dönemdeki bir oturum kaydı (devam özeti takvimi).
class AttendanceHistoryItem {
  const AttendanceHistoryItem({
    required this.sessionId,
    required this.courseId,
    required this.courseCode,
    required this.courseName,
    required this.startedAt,
    required this.present,
    this.manual = false,
  });

  final int sessionId;
  final int courseId;
  final String courseCode;
  final String courseName;
  final DateTime startedAt;
  final bool present;
  final bool manual;

  factory AttendanceHistoryItem.fromJson(Map<String, dynamic> json) => AttendanceHistoryItem(
    sessionId: json['session_id'] as int,
    courseId: json['course_id'] as int,
    courseCode: json['course_code'] as String,
    courseName: json['course_name'] as String,
    startedAt: DateTime.parse(json['started_at'] as String).toLocal(),
    present: json['status'] == 'present',
    manual: json['source'] == 'manual',
  );
}
