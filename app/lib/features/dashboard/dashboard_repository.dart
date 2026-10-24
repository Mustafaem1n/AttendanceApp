import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../absence/models.dart';
import '../attendance/models.dart';
import '../courses/models.dart';

/// Hakkı 1 kalan / biten / aşılan öğrenci (yalnızca hak tanımlı derslerde).
class AtRiskStudent {
  const AtRiskStudent({
    required this.studentId,
    required this.firstName,
    required this.lastName,
    required this.courseId,
    required this.courseCode,
    required this.sectionId,
    required this.summary,
    this.studentNo,
    this.sectionName,
  });

  final int studentId;
  final String firstName;
  final String lastName;
  final String? studentNo;
  final int courseId;
  final String courseCode;
  final int sectionId;
  final String? sectionName;
  final AbsenceSummary summary;

  String get fullName => '$firstName $lastName';

  factory AtRiskStudent.fromJson(Map<String, dynamic> json) {
    final s = json['student'] as Map<String, dynamic>;
    return AtRiskStudent(
      studentId: s['id'] as int,
      firstName: s['first_name'] as String,
      lastName: s['last_name'] as String,
      studentNo: s['student_no'] as String?,
      courseId: json['course_id'] as int,
      courseCode: json['course_code'] as String,
      sectionId: json['section_id'] as int,
      sectionName: json['section_name'] as String?,
      summary: AbsenceSummary.fromJson(json['summary'] as Map<String, dynamic>),
    );
  }
}

class TeacherDashboard {
  const TeacherDashboard({
    this.openSessions = const [],
    this.recentSessions = const [],
    this.atRisk = const [],
  });

  final List<SessionSummary> openSessions;

  /// En yeni önce.
  final List<SessionSummary> recentSessions;
  final List<AtRiskStudent> atRisk;

  factory TeacherDashboard.fromJson(Map<String, dynamic> json) => TeacherDashboard(
    openSessions: [
      for (final s in json['open_sessions'] as List<dynamic>)
        SessionSummary.fromJson(s as Map<String, dynamic>),
    ],
    recentSessions: [
      for (final s in json['recent_sessions'] as List<dynamic>)
        SessionSummary.fromJson(s as Map<String, dynamic>),
    ],
    atRisk: [
      for (final s in json['at_risk'] as List<dynamic>)
        AtRiskStudent.fromJson(s as Map<String, dynamic>),
    ],
  );
}

class SystemStats {
  const SystemStats({
    required this.teachers,
    required this.students,
    required this.disabledAccounts,
    required this.courses,
    required this.sessionsToday,
    required this.openSessions,
    required this.pendingRequests,
    this.activeTerm,
  });

  final Term? activeTerm;
  final int teachers;
  final int students;
  final int disabledAccounts;
  final int courses;
  final int sessionsToday;
  final int openSessions;
  final int pendingRequests;

  factory SystemStats.fromJson(Map<String, dynamic> json) => SystemStats(
    activeTerm: json['active_term'] == null
        ? null
        : Term.fromJson(json['active_term'] as Map<String, dynamic>),
    teachers: json['teachers'] as int,
    students: json['students'] as int,
    disabledAccounts: json['disabled_accounts'] as int,
    courses: json['courses'] as int,
    sessionsToday: json['sessions_today'] as int,
    openSessions: json['open_sessions'] as int,
    pendingRequests: json['pending_requests'] as int,
  );
}

class DashboardRepository {
  DashboardRepository(this._dio);

  final Dio _dio;

  Future<TeacherDashboard> teacher() => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>('/admin/dashboard');
    return TeacherDashboard.fromJson(res.data!);
  });

  Future<SystemStats> stats() => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>('/super/stats');
    return SystemStats.fromJson(res.data!);
  });
}

final dashboardRepositoryProvider = Provider<DashboardRepository>(
  (ref) => DashboardRepository(ref.watch(dioProvider)),
);

final teacherDashboardProvider = FutureProvider.autoDispose<TeacherDashboard>(
  (ref) => ref.watch(dashboardRepositoryProvider).teacher(),
);

final systemStatsProvider = FutureProvider.autoDispose<SystemStats>(
  (ref) => ref.watch(dashboardRepositoryProvider).stats(),
);
