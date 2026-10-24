import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../absence/models.dart';

class MatrixColumn {
  const MatrixColumn({required this.sessionId, required this.label});

  final int sessionId;

  /// "20.10.2026" (aynı gün birden fazla oturum varsa saatle).
  final String label;
}

class MatrixCell {
  const MatrixCell({this.recordId, this.present});

  /// `null`: öğrenci o oturumda o şubede değildi (düzeltilemez).
  final int? recordId;
  final bool? present;
}

class MatrixRow {
  const MatrixRow({
    required this.studentId,
    required this.studentNo,
    required this.name,
    required this.section,
    required this.cells,
    required this.summary,
  });

  final int studentId;
  final String studentNo;
  final String name;
  final String section;
  final List<MatrixCell> cells;
  final AbsenceSummary summary;
}

/// Dışa aktarılan devam matrisinin ekrandaki hali.
class AttendanceMatrix {
  const AttendanceMatrix({required this.title, required this.columns, required this.rows});

  final String title;
  final List<MatrixColumn> columns;
  final List<MatrixRow> rows;

  factory AttendanceMatrix.fromJson(Map<String, dynamic> json) => AttendanceMatrix(
    title: json['title'] as String,
    columns: [
      for (final c in json['columns'] as List<dynamic>)
        MatrixColumn(
          sessionId: (c as Map<String, dynamic>)['session_id'] as int,
          label: c['label'] as String,
        ),
    ],
    rows: [
      for (final r in json['rows'] as List<dynamic>)
        MatrixRow(
          studentId: (r as Map<String, dynamic>)['student_id'] as int,
          studentNo: r['student_no'] as String,
          name: r['name'] as String,
          section: r['section'] as String,
          cells: [
            for (final cell in r['cells'] as List<dynamic>)
              MatrixCell(
                recordId: (cell as Map<String, dynamic>)['record_id'] as int?,
                present: switch (cell['status']) {
                  'present' => true,
                  'absent' => false,
                  _ => null,
                },
              ),
          ],
          summary: AbsenceSummary.fromJson(r['summary'] as Map<String, dynamic>),
        ),
    ],
  );
}

class AttendanceMatrixRepository {
  AttendanceMatrixRepository(this._dio);

  final Dio _dio;

  Future<AttendanceMatrix> get(int courseId, {int? sectionId}) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/admin/attendance-matrix',
      queryParameters: {'course_id': courseId, 'section_id': ?sectionId},
    );
    return AttendanceMatrix.fromJson(res.data!);
  });
}

final attendanceMatrixRepositoryProvider = Provider<AttendanceMatrixRepository>(
  (ref) => AttendanceMatrixRepository(ref.watch(dioProvider)),
);

typedef MatrixQuery = ({int courseId, int? sectionId});

final attendanceMatrixProvider = FutureProvider.autoDispose.family<AttendanceMatrix, MatrixQuery>(
  (ref, q) => ref.watch(attendanceMatrixRepositoryProvider).get(q.courseId, sectionId: q.sectionId),
);
