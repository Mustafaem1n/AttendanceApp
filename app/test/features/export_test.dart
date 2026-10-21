import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yoklama/core/api_error.dart';
import 'package:yoklama/core/file_saver/file_saver.dart';
import 'package:yoklama/features/auth/user.dart';
import 'package:yoklama/features/courses/models.dart';
import 'package:yoklama/features/export/export_repository.dart';

import '../fakes.dart';
import '../helpers.dart';

class _FakeExportRepository extends ExportRepository {
  _FakeExportRepository() : super(Dio());

  final calls = <Map<String, Object?>>[];
  ApiException? failWith;

  @override
  Future<ExportFile> download({
    required int courseId,
    required ExportFormat format,
    int? sectionId,
    DateTime? from,
    DateTime? to,
  }) async {
    calls.add({'course': courseId, 'section': sectionId, 'format': format, 'from': from});
    if (failWith != null) throw failWith!;
    return ExportFile(
      Uint8List.fromList([1, 2, 3]),
      'MAT101_Şube_1.${format.name}',
      format.mimeType,
    );
  }
}

void main() {
  test('Dosya adı: UTF-8 adı varsa o, yoksa ASCII ad', () {
    expect(
      ExportRepository.filenameFrom(
        "attachment; filename=\"MAT101_Sube_1.xlsx\"; filename*=UTF-8''MAT101_%C5%9Eube_1.xlsx",
      ),
      'MAT101_Şube_1.xlsx',
    );
    expect(ExportRepository.filenameFrom('attachment; filename="FIZ101.csv"'), 'FIZ101.csv');
    expect(ExportRepository.filenameFrom(null), isNull);
  });

  testWidgets('Ders detayı → Dışa aktar: şube + CSV seçilip dosya teslim edilir', (tester) async {
    setScreenSize(tester, height: 1000);
    final courses = FakeCoursesRepository()
      ..courses = [
        Course(
          id: 1,
          code: 'MAT101',
          name: 'Matematik I',
          sections: [
            Section(id: 10, name: '1', slots: [slotOf(1, 9, 12)]),
            Section(id: 11, name: '2', slots: [slotOf(2, 13, 16)]),
          ],
        ),
      ];
    final repo = _FakeExportRepository();
    final delivered = <(String, int, String)>[];
    final auth = await pumpApp(
      tester,
      courses: courses,
      overrides: [
        exportRepositoryProvider.overrideWithValue(repo),
        fileSaverProvider.overrideWithValue((
          Uint8List bytes,
          String name,
          String mime, {
          Rect? origin,
        }) async {
          delivered.add((name, bytes.length, mime));
        }),
      ],
    );
    await loginAs(tester, auth, UserRole.admin);

    await tester.tap(find.text('Matematik I'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Dışa aktar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tüm dönem'), findsOneWidget);

    await tester.tap(find.text('Tüm şubeler'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Şube 1').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('CSV'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Dışa aktar'));
    await tester.pumpAndSettle();

    expect(repo.calls.single, {
      'course': 1,
      'section': 10,
      'format': ExportFormat.csv,
      'from': null, // tüm dönem
    });
    expect(delivered.single, ('MAT101_Şube_1.csv', 3, 'text/csv'));
    expect(find.text('Dosya hazır: MAT101_Şube_1.csv'), findsOneWidget);

    repo.failWith = const ApiException('INVALID_DATE_RANGE', statusCode: 422);
    await tester.tap(find.widgetWithText(FilledButton, 'Dışa aktar'));
    await tester.pumpAndSettle();
    expect(find.text('Başlangıç tarihi bitişten sonra olamaz.'), findsOneWidget);
  });
}
