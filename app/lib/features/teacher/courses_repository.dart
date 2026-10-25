import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../courses/models.dart';

class SectionInput {
  const SectionInput({required this.slots, this.name, this.classroom});

  final String? name;
  final String? classroom;
  final List<Slot> slots;

  Map<String, dynamic> toJson() => {
    'name': name,
    'classroom': classroom,
    'slots': [for (final s in slots) s.toJson()],
  };
}

class CoursesRepository {
  CoursesRepository(this._dio);

  final Dio _dio;

  Future<List<Course>> list({int? termId, bool includeArchived = false}) => guardApi(() async {
    final res = await _dio.get<List<dynamic>>(
      '/admin/courses',
      queryParameters: {'term_id': ?termId, if (includeArchived) 'include_archived': true},
    );
    return [for (final c in res.data!) Course.fromJson(c as Map<String, dynamic>)];
  });

  Future<Course> get(int id) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>('/admin/courses/$id');
    return Course.fromJson(res.data!);
  });

  /// Aynı kodla dersin varsa sunucu şubeyi o derse ekler.
  Future<Course> create({
    required String code,
    required String name,
    int? absenceLimit,
    bool qrAutoEnroll = true,
    required SectionInput section,
  }) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/admin/courses',
      data: {
        'code': code,
        'name': name,
        'absence_limit': absenceLimit,
        'qr_auto_enroll': qrAutoEnroll,
        'section': section.toJson(),
      },
    );
    return Course.fromJson(res.data!);
  });

  Future<Course> update(
    int id, {
    required String code,
    required String name,
    int? absenceLimit,
    bool qrAutoEnroll = true,
  }) => guardApi(() async {
    final res = await _dio.put<Map<String, dynamic>>(
      '/admin/courses/$id',
      data: {
        'code': code,
        'name': name,
        'absence_limit': absenceLimit,
        'qr_auto_enroll': qrAutoEnroll,
      },
    );
    return Course.fromJson(res.data!);
  });

  /// `deleted` veya `archived` döner.
  Future<String> delete(int id) => guardApi(() async {
    final res = await _dio.delete<Map<String, dynamic>>('/admin/courses/$id');
    return res.data!['result'] as String;
  });

  Future<Course> addSection(int courseId, SectionInput section) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/admin/courses/$courseId/sections',
      data: section.toJson(),
    );
    return Course.fromJson(res.data!);
  });

  Future<Section> updateSection(int id, SectionInput section) => guardApi(() async {
    final res = await _dio.put<Map<String, dynamic>>('/admin/sections/$id', data: section.toJson());
    return Section.fromJson(res.data!);
  });

  Future<String> deleteSection(int id) => guardApi(() async {
    final res = await _dio.delete<Map<String, dynamic>>('/admin/sections/$id');
    return res.data!['result'] as String;
  });

  Future<List<SectionStudent>> students(int sectionId) => guardApi(() async {
    final res = await _dio.get<List<dynamic>>('/admin/sections/$sectionId/students');
    return [for (final s in res.data!) SectionStudent.fromJson(s as Map<String, dynamic>)];
  });

  Future<List<ScheduleEntry>> schedule() => guardApi(() async {
    final res = await _dio.get<List<dynamic>>('/admin/schedule');
    return [for (final e in res.data!) ScheduleEntry.fromJson(e as Map<String, dynamic>)];
  });
}

final coursesRepositoryProvider = Provider<CoursesRepository>(
  (ref) => CoursesRepository(ref.watch(dioProvider)),
);

final teacherCoursesProvider = FutureProvider.autoDispose<List<Course>>(
  (ref) => ref.watch(coursesRepositoryProvider).list(),
);

final courseProvider = FutureProvider.autoDispose.family<Course, int>(
  (ref, id) => ref.watch(coursesRepositoryProvider).get(id),
);

final sectionStudentsProvider = FutureProvider.autoDispose.family<List<SectionStudent>, int>(
  (ref, id) => ref.watch(coursesRepositoryProvider).students(id),
);

final teacherScheduleProvider = FutureProvider.autoDispose<List<ScheduleEntry>>(
  (ref) => ref.watch(coursesRepositoryProvider).schedule(),
);

/// Ders/şube değiştiğinde ilgili listeleri tazeler.
void invalidateTeacherCourses(WidgetRef ref) {
  ref
    ..invalidate(teacherCoursesProvider)
    ..invalidate(courseProvider)
    ..invalidate(teacherScheduleProvider)
    ..invalidate(sectionStudentsProvider);
}
