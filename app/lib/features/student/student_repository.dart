import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../courses/models.dart';

class StudentRepository {
  StudentRepository(this._dio);

  final Dio _dio;

  Future<List<SearchResult>> search(String code) => guardApi(() async {
    final res = await _dio.get<List<dynamic>>('/courses/search', queryParameters: {'code': code});
    return [for (final r in res.data!) SearchResult.fromJson(r as Map<String, dynamic>)];
  });

  Future<Enrollment> enroll(int sectionId) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/enrollments',
      data: {'section_id': sectionId},
    );
    return Enrollment.fromJson(res.data!);
  });

  Future<void> leave(int enrollmentId) =>
      guardApi(() => _dio.delete<void>('/enrollments/$enrollmentId'));

  Future<List<Enrollment>> enrollments() => guardApi(() async {
    final res = await _dio.get<List<dynamic>>('/me/enrollments');
    return [for (final e in res.data!) Enrollment.fromJson(e as Map<String, dynamic>)];
  });

  Future<List<ScheduleEntry>> schedule() => guardApi(() async {
    final res = await _dio.get<List<dynamic>>('/me/schedule');
    return [for (final e in res.data!) ScheduleEntry.fromJson(e as Map<String, dynamic>)];
  });
}

final studentRepositoryProvider = Provider<StudentRepository>(
  (ref) => StudentRepository(ref.watch(dioProvider)),
);

final myEnrollmentsProvider = FutureProvider.autoDispose<List<Enrollment>>(
  (ref) => ref.watch(studentRepositoryProvider).enrollments(),
);

final myScheduleProvider = FutureProvider.autoDispose<List<ScheduleEntry>>(
  (ref) => ref.watch(studentRepositoryProvider).schedule(),
);

final courseSearchProvider = FutureProvider.autoDispose.family<List<SearchResult>, String>(
  (ref, code) => ref.watch(studentRepositoryProvider).search(code),
);

void invalidateStudentCourses(WidgetRef ref) {
  ref
    ..invalidate(myEnrollmentsProvider)
    ..invalidate(myScheduleProvider)
    ..invalidate(courseSearchProvider);
}
