import 'package:flutter/material.dart';

import '../absence/models.dart';

TimeOfDay parseTime(String value) {
  final parts = value.split(':');
  return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
}

String formatTime(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

int minutesOf(TimeOfDay t) => t.hour * 60 + t.minute;

DateTime _date(Object? v) => DateTime.parse(v! as String).toLocal();

class Term {
  const Term({
    required this.id,
    required this.name,
    required this.startDate,
    required this.endDate,
    required this.isActive,
  });

  final int id;
  final String name;
  final DateTime startDate;
  final DateTime endDate;
  final bool isActive;

  factory Term.fromJson(Map<String, dynamic> json) => Term(
    id: json['id'] as int,
    name: json['name'] as String,
    startDate: DateTime.parse(json['start_date'] as String),
    endDate: DateTime.parse(json['end_date'] as String),
    isActive: json['is_active'] as bool,
  );
}

/// Haftalık ders saati. `weekday`: 0 = Pazartesi.
class Slot {
  const Slot({required this.weekday, required this.start, required this.end, this.id});

  final int? id;
  final int weekday;
  final TimeOfDay start;
  final TimeOfDay end;

  factory Slot.fromJson(Map<String, dynamic> json) => Slot(
    id: json['id'] as int?,
    weekday: json['weekday'] as int,
    start: parseTime(json['start_time'] as String),
    end: parseTime(json['end_time'] as String),
  );

  Map<String, dynamic> toJson() => {
    'weekday': weekday,
    'start_time': formatTime(start),
    'end_time': formatTime(end),
  };
}

class Section {
  const Section({
    required this.id,
    required this.slots,
    this.name,
    this.classroom,
    this.isArchived = false,
    this.studentCount = 0,
    this.isEnrolled = false,
  });

  final int id;
  final String? name;
  final String? classroom;
  final bool isArchived;
  final List<Slot> slots;
  final int studentCount;

  /// Yalnızca öğrenci aramasında anlamlı.
  final bool isEnrolled;

  factory Section.fromJson(Map<String, dynamic> json) => Section(
    id: json['id'] as int,
    name: json['name'] as String?,
    classroom: json['classroom'] as String?,
    isArchived: json['is_archived'] as bool? ?? false,
    slots: [
      for (final s in json['slots'] as List<dynamic>) Slot.fromJson(s as Map<String, dynamic>),
    ],
    studentCount: json['student_count'] as int? ?? 0,
    isEnrolled: json['is_enrolled'] as bool? ?? false,
  );
}

class Course {
  const Course({
    required this.id,
    required this.code,
    required this.name,
    this.absenceLimit,
    this.qrAutoEnroll = true,
    required this.sections,
    this.isArchived = false,
  });

  final int id;
  final String code;
  final String name;

  /// Devamsızlık hakkı (oturum sayısı); `null` = sınır yok.
  final int? absenceLimit;

  /// Kayıtlı olmayan öğrenci yoklama QR'ını okutunca derse otomatik kaydedilir.
  final bool qrAutoEnroll;
  final bool isArchived;
  final List<Section> sections;

  factory Course.fromJson(Map<String, dynamic> json) => Course(
    id: json['id'] as int,
    code: json['code'] as String,
    name: json['name'] as String,
    absenceLimit: json['absence_limit'] as int?,
    qrAutoEnroll: json['qr_auto_enroll'] as bool? ?? true,
    isArchived: json['is_archived'] as bool? ?? false,
    sections: [
      for (final s in json['sections'] as List<dynamic>)
        Section.fromJson(s as Map<String, dynamic>),
    ],
  );
}

class ScheduleEntry {
  const ScheduleEntry({
    required this.slot,
    required this.courseId,
    required this.courseCode,
    required this.courseName,
    required this.sectionId,
    required this.teacherName,
    this.sectionName,
    this.classroom,
  });

  final Slot slot;
  final int courseId;
  final String courseCode;
  final String courseName;
  final int sectionId;
  final String? sectionName;
  final String? classroom;
  final String teacherName;

  factory ScheduleEntry.fromJson(Map<String, dynamic> json) => ScheduleEntry(
    slot: Slot(
      id: json['slot_id'] as int,
      weekday: json['weekday'] as int,
      start: parseTime(json['start_time'] as String),
      end: parseTime(json['end_time'] as String),
    ),
    courseId: json['course_id'] as int,
    courseCode: json['course_code'] as String,
    courseName: json['course_name'] as String,
    sectionId: json['section_id'] as int,
    sectionName: json['section_name'] as String?,
    classroom: json['classroom'] as String?,
    teacherName: json['teacher_name'] as String,
  );
}

class SearchResult {
  const SearchResult({
    required this.courseId,
    required this.code,
    required this.name,
    required this.teacherName,
    required this.sections,
    this.enrolledSectionId,
  });

  final int courseId;
  final String code;
  final String name;
  final String teacherName;
  final int? enrolledSectionId;
  final List<Section> sections;

  factory SearchResult.fromJson(Map<String, dynamic> json) => SearchResult(
    courseId: json['course_id'] as int,
    code: json['code'] as String,
    name: json['name'] as String,
    teacherName: json['teacher_name'] as String,
    enrolledSectionId: json['enrolled_section_id'] as int?,
    sections: [
      for (final s in json['sections'] as List<dynamic>)
        Section.fromJson(s as Map<String, dynamic>),
    ],
  );
}

class Enrollment {
  const Enrollment({
    required this.id,
    required this.courseId,
    required this.courseCode,
    required this.courseName,
    required this.teacherName,
    this.absenceLimit,
    required this.section,
    required this.enrolledAt,
  });

  final int id;
  final int courseId;
  final String courseCode;
  final String courseName;
  final String teacherName;

  /// Devamsızlık hakkı (oturum sayısı); `null` = sınır yok.
  final int? absenceLimit;
  final Section section;
  final DateTime enrolledAt;

  factory Enrollment.fromJson(Map<String, dynamic> json) => Enrollment(
    id: json['id'] as int,
    courseId: json['course_id'] as int,
    courseCode: json['course_code'] as String,
    courseName: json['course_name'] as String,
    teacherName: json['teacher_name'] as String,
    absenceLimit: json['absence_limit'] as int?,
    section: Section.fromJson(json['section'] as Map<String, dynamic>),
    enrolledAt: _date(json['enrolled_at']),
  );
}

class SectionStudent {
  const SectionStudent({
    required this.enrollmentId,
    required this.studentId,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.attendance,
    this.studentNo,
  });

  final int enrollmentId;
  final int studentId;
  final String firstName;
  final String lastName;
  final String email;
  final String? studentNo;
  final AbsenceSummary attendance;

  String get fullName => '$firstName $lastName';

  factory SectionStudent.fromJson(Map<String, dynamic> json) {
    final s = json['student'] as Map<String, dynamic>;
    return SectionStudent(
      enrollmentId: json['enrollment_id'] as int,
      studentId: s['id'] as int,
      firstName: s['first_name'] as String,
      lastName: s['last_name'] as String,
      email: s['email'] as String,
      studentNo: s['student_no'] as String?,
      attendance: AbsenceSummary.fromJson(json['attendance'] as Map<String, dynamic>),
    );
  }
}

/// Çakışma hatasının `details.conflicts` öğesi.
class ScheduleConflict {
  const ScheduleConflict({
    required this.weekday,
    required this.start,
    required this.end,
    this.courseCode,
    this.sectionName,
  });

  final int weekday;
  final TimeOfDay start;
  final TimeOfDay end;

  /// `null` = formdaki satırlar kendi aralarında çakışıyor.
  final String? courseCode;
  final String? sectionName;

  factory ScheduleConflict.fromJson(Map<String, dynamic> json) => ScheduleConflict(
    weekday: json['weekday'] as int,
    start: parseTime(json['start_time'] as String),
    end: parseTime(json['end_time'] as String),
    courseCode: json['course_code'] as String?,
    sectionName: json['section_name'] as String?,
  );
}
