import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../core/api_error.dart';

enum ExportFormat {
  xlsx('application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'),
  csv('text/csv');

  const ExportFormat(this.mimeType);
  final String mimeType;
}

class ExportFile {
  const ExportFile(this.bytes, this.filename, this.mimeType);

  final Uint8List bytes;
  final String filename;
  final String mimeType;
}

class ExportRepository {
  ExportRepository(this._dio);

  final Dio _dio;
  static final _day = DateFormat('yyyy-MM-dd');

  /// Ders (sectionId yoksa tüm şubeler) veya şube bazında devam matrisi.
  Future<ExportFile> download({
    required int courseId,
    required ExportFormat format,
    int? sectionId,
    DateTime? from,
    DateTime? to,
  }) => guardApi(() async {
    final res = await _dio.get<List<int>>(
      '/admin/export',
      queryParameters: {
        'course_id': courseId,
        'format': format.name,
        'section_id': ?sectionId,
        if (from != null) 'date_from': _day.format(from),
        if (to != null) 'date_to': _day.format(to),
      },
      options: Options(responseType: ResponseType.bytes),
    );
    return ExportFile(
      Uint8List.fromList(res.data!),
      filenameFrom(res.headers.value('content-disposition')) ?? 'yoklama.${format.name}',
      format.mimeType,
    );
  });

  /// `filename*=UTF-8''…` (Türkçe karakterli) varsa onu, yoksa `filename="…"` kullanır.
  static String? filenameFrom(String? header) {
    if (header == null) return null;
    final utf8 = RegExp(r"filename\*=UTF-8''([^;]+)").firstMatch(header);
    if (utf8 != null) return Uri.decodeComponent(utf8.group(1)!);
    return RegExp(r'filename="([^"]+)"').firstMatch(header)?.group(1);
  }
}

final exportRepositoryProvider = Provider<ExportRepository>(
  (ref) => ExportRepository(ref.watch(dioProvider)),
);
