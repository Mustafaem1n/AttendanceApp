import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:yoklama/core/api_error.dart';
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

  @override
  Future<List<Term>> list() async => [?activeTerm];
}

class FakeCoursesRepository extends CoursesRepository {
  FakeCoursesRepository() : super(Dio());

  List<ScheduleEntry> scheduleEntries = [];
  List<Course> courses = [];
  ApiException? failWith;
  final created = <Map<String, dynamic>>[];

  @override
  Future<List<ScheduleEntry>> schedule() async => scheduleEntries;

  @override
  Future<List<Course>> list({int? termId, bool includeArchived = false}) async => courses;

  @override
  Future<Course> get(int id) async => courses.firstWhere((c) => c.id == id);

  @override
  Future<Course> create({
    required String code,
    required String name,
    required int absenceLimitPct,
    required SectionInput section,
  }) async {
    if (failWith != null) throw failWith!;
    created.add({
      'code': code,
      'name': name,
      'absence_limit_pct': absenceLimitPct,
      'section': section.toJson(),
    });
    final course = Course(
      id: 1,
      code: code,
      name: name,
      absenceLimitPct: absenceLimitPct,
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
      absenceLimitPct: 30,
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
}
