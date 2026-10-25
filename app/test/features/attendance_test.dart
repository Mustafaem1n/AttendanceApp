import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:yoklama/core/api_error.dart';
import 'package:yoklama/core/clock.dart';
import 'package:yoklama/features/attendance/attendance_repository.dart';
import 'package:yoklama/features/attendance/models.dart';
import 'package:yoklama/features/attendance/qr_screen.dart';
import 'package:yoklama/features/attendance/qr_token.dart';
import 'package:yoklama/features/attendance/scan_screen.dart';
import 'package:yoklama/features/attendance/scanner_view.dart';
import 'package:yoklama/features/auth/user.dart';

import '../fakes.dart';
import '../helpers.dart';

/// Periyot sınırına denk gelmesin diye x.5 sn.
final t0 = DateTime.fromMillisecondsSinceEpoch(1700000005500, isUtc: true);

String _payloadOnScreen(WidgetTester tester) =>
    tester.widget<QrPayloadView>(find.byType(QrPayloadView).last).payload;

void main() {
  group('Öğretmen QR ekranı', () {
    late DateTime now;
    late StreamController<Map<String, dynamic>> feed;
    late FakeAttendanceRepository repo;

    Future<void> openQr(WidgetTester tester, {Duration skew = Duration.zero}) async {
      setScreenSize(tester, height: 1000);
      now = t0.add(skew); // cihaz saati sunucudan farklı olabilir
      feed = StreamController.broadcast();
      repo = FakeAttendanceRepository()..detail = sessionDetail(serverTime: t0);
      final auth = await pumpApp(
        tester,
        attendance: repo,
        overrides: [
          clockProvider.overrideWithValue(() => now),
          sessionFeedProvider.overrideWithValue((_) => feed.stream),
        ],
      );
      await loginAs(tester, auth, UserRole.admin);
      unawaited(
        GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/teacher/sessions/7'),
      );
      await tester.pumpAndSettle();
    }

    Future<void> advance(WidgetTester tester, Duration d) async {
      now = now.add(d);
      await tester.pump(QrScreen.tick);
      await tester.pump(const Duration(milliseconds: 500)); // geçiş animasyonu
    }

    testWidgets('QR sunucu saatine göre üretilir ve 5 sn\'de bir değişir', (tester) async {
      // Öğretmenin telefonu 1 dk ileride: offset ile düzeltilmeli
      await openQr(tester, skew: const Duration(minutes: 1));
      final secret = QrToken.decodeSecret(testSecret);
      expect(_payloadOnScreen(tester), QrToken.build(secret, 7, 1700000005.5));
      expect(find.text('0 / 3 katıldı'), findsOneWidget);
      expect(find.text('10:00 kaldı'), findsOneWidget);

      await advance(tester, const Duration(seconds: 4)); // 1700000009.5: aynı periyot
      expect(_payloadOnScreen(tester), QrToken.build(secret, 7, 1700000005.5));

      await advance(tester, const Duration(seconds: 1)); // 1700000010.5: yeni periyot
      expect(_payloadOnScreen(tester), QrToken.build(secret, 7, 1700000010.5));
      expect(find.text('09:55 kaldı'), findsOneWidget);
    });

    testWidgets('Canlı katılımlar sayacı ve listeyi günceller', (tester) async {
      await openQr(tester);
      feed.add({
        'type': 'scan',
        'present_count': 1,
        'total_count': 3,
        'participant': {
          'student_id': 5,
          'first_name': 'Ali',
          'last_name': 'Veli',
          'student_no': '2026001',
          'scanned_at': t0.toIso8601String(),
        },
      });
      await tester.pump(); // olay (mikro görev)
      await tester.pump(); // yeniden çizim
      expect(find.text('1 / 3 katıldı'), findsOneWidget);
      expect(find.text('Ali Veli'), findsOneWidget);
      expect(find.text('Katılanlar (1)'), findsOneWidget);
    });

    testWidgets('Bitir: onay → kapanış özeti', (tester) async {
      await openQr(tester);
      await tester.tap(find.text('Bitir'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Bitir'),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.closed, [7]);
      expect(find.text('Yoklama kapandı'), findsOneWidget);
      expect(find.text('0 öğrenci katıldı, 3 öğrenci gelmedi.'), findsOneWidget);
    });

    testWidgets('Süre dolunca kendiliğinden kapanır', (tester) async {
      await openQr(tester);
      await advance(tester, const Duration(minutes: 10));
      await tester.pumpAndSettle();
      expect(repo.closed, [7]);
      expect(find.text('Yoklama kapandı'), findsOneWidget);
    });

    testWidgets('Sunucu "closed" olayı gönderirse özet gösterilir', (tester) async {
      await openQr(tester);
      feed.add({'type': 'closed', 'present_count': 2, 'total_count': 3});
      await tester.pumpAndSettle();
      expect(find.text('2 öğrenci katıldı, 1 öğrenci gelmedi.'), findsOneWidget);
    });
  });

  group('Yoklama başlat', () {
    SessionCandidate candidate(int section, String name) => SessionCandidate(
      sectionId: section,
      courseId: 1,
      courseCode: 'MAT101',
      courseName: 'Matematik I',
      sectionName: name,
      slot: slotOf(1, 9, 12),
    );

    Future<FakeAttendanceRepository> open(WidgetTester tester, List<SessionCandidate> m) async {
      setScreenSize(tester, height: 1000);
      final repo = FakeAttendanceRepository()
        ..suggestResult = SuggestResult(matches: m, openSessions: const [])
        ..detail = sessionDetail(serverTime: t0);
      final auth = await pumpApp(
        tester,
        attendance: repo,
        overrides: [sessionFeedProvider.overrideWithValue((_) => const Stream.empty())],
      );
      await loginAs(tester, auth, UserRole.admin);
      await tester.tap(find.text('Yoklama Al'));
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets('Tek eşleşme otomatik seçilir; süre seçilip başlatılır', (tester) async {
      final repo = await open(tester, [candidate(10, '1')]);
      expect(find.text('Şu anki dersin'), findsOneWidget);
      expect(find.text('MAT101 – Şube 1'), findsOneWidget);

      await tester.tap(find.text('15 dk'));
      await tester.tap(find.text('Başlat'));
      await tester.pumpAndSettle();
      expect(repo.started, [(10, 15)]);
      expect(find.byType(QrScreen), findsOneWidget);
    });

    testWidgets('Birden fazla eşleşmede şube seçtirilir', (tester) async {
      final repo = await open(tester, [candidate(10, '1'), candidate(11, '2')]);
      expect(find.textContaining('Birden fazla ders eşleşti'), findsOneWidget);
      await tester.tap(find.text('MAT101 – Şube 2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Başlat'));
      await tester.pumpAndSettle();
      expect(repo.started, [(11, 10)]);
    });
  });

  group('Öğrenci', () {
    late StreamController<String> camera;

    Future<FakeAttendanceRepository> openScanner(WidgetTester tester) async {
      setScreenSize(tester);
      camera = StreamController();
      final repo = FakeAttendanceRepository()
        ..active = ActiveSession(
          sessionId: 7,
          courseCode: 'MAT101',
          courseName: 'Matematik I',
          sectionName: '1',
          endsAt: t0,
          alreadyMarked: false,
        );
      final auth = await pumpApp(
        tester,
        attendance: repo,
        overrides: [
          scannerViewProvider.overrideWithValue(
            (onCode) => _FakeCamera(codes: camera.stream, onCode: onCode),
          ),
        ],
      );
      await loginAs(tester, auth, UserRole.student);
      return repo;
    }

    testWidgets('Açık yoklama varsa düğme aktif; okutma başarılı', (tester) async {
      final repo = await openScanner(tester);
      expect(find.text('MAT101 yoklaması açık'), findsOneWidget);

      await tester.tap(find.text('Yoklamaya Katıl'));
      await tester.pumpAndSettle();
      expect(find.byType(ScanScreen), findsOneWidget);

      camera.add('YKL1|7|170000000|abc');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(repo.scanned, ['YKL1|7|170000000|abc']);
      expect(find.text('MAT101 – Şube 1 yoklamasına katıldın'), findsOneWidget);

      await tester.pump(ScanScreen.successHold);
      await tester.pumpAndSettle();
      expect(find.byType(ScanScreen), findsNothing); // ana sayfaya döndü
    });

    testWidgets('Hata: sebep gösterilir, tekrar okutulabilir', (tester) async {
      final repo = await openScanner(tester);
      repo.onScan = (_) => const ApiException('QR_EXPIRED', statusCode: 400);
      await tester.tap(find.text('Yoklamaya Katıl'));
      await tester.pumpAndSettle();

      camera.add('YKL1|7|1|x');
      await tester.pumpAndSettle();
      expect(find.text('QR kodunun süresi doldu, tekrar okut.'), findsOneWidget);

      // Overlay açıkken gelen okutmalar yok sayılır
      camera.add('YKL1|7|2|y');
      await tester.pumpAndSettle();
      expect(repo.scanned, hasLength(1));

      await tester.tap(find.text('Tekrar okut'));
      await tester.pumpAndSettle();
      repo.onScan = null;
      camera.add('YKL1|7|2|y');
      await tester.pumpAndSettle();
      expect(find.text('MAT101 – Şube 1 yoklamasına katıldın'), findsOneWidget);
    });

    testWidgets('Kayıtlı olmayan öğrenci QR ile derse kaydolur', (tester) async {
      final repo = await openScanner(tester);
      repo.onScan = (_) => const ScanResult(
        courseCode: 'MAT101',
        courseName: 'Matematik I',
        sectionName: '1',
        enrolled: true,
        backfilledAbsences: 2,
      );
      await tester.tap(find.text('Yoklamaya Katıl'));
      await tester.pumpAndSettle();
      camera.add('YKL1|7|170000000|abc');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('MAT101 – Şube 1 dersine kaydoldun ve yoklaman alındı'), findsOneWidget);
      expect(find.text('Matematik I\nÖnceki 2 oturum devamsızlık olarak yazıldı'), findsOneWidget);
      await tester.pump(ScanScreen.successHold);
      await tester.pumpAndSettle();
    });

    testWidgets('Başka şubenin QR\'ı reddedilir', (tester) async {
      final repo = await openScanner(tester);
      repo.onScan = (_) => const ApiException('OTHER_SECTION', statusCode: 409);
      await tester.tap(find.text('Yoklamaya Katıl'));
      await tester.pumpAndSettle();
      camera.add('YKL1|7|1|x');
      await tester.pumpAndSettle();
      expect(
        find.text('Bu derste başka bir şubeye kayıtlısın. Kendi şubenin yoklamasına katıl.'),
        findsOneWidget,
      );
    });

    testWidgets('Yoklama QR\'ı olmayan kod sunucuya gönderilmez', (tester) async {
      final repo = await openScanner(tester);
      await tester.tap(find.text('Yoklamaya Katıl'));
      await tester.pumpAndSettle();
      camera.add('https://ornek.com');
      await tester.pumpAndSettle();
      expect(repo.scanned, isEmpty);
      expect(find.text('Bu bir yoklama QR kodu değil.'), findsOneWidget);
    });

    testWidgets('Zaten katıldıysa düğme pasif', (tester) async {
      setScreenSize(tester);
      final repo = FakeAttendanceRepository()
        ..active = ActiveSession(
          sessionId: 7,
          courseCode: 'MAT101',
          courseName: 'Matematik I',
          endsAt: t0,
          alreadyMarked: true,
        );
      final auth = await pumpApp(tester, attendance: repo);
      await loginAs(tester, auth, UserRole.student);
      expect(find.text('Bu yoklamaya katıldın ✓'), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.ancestor(of: find.text('Yoklamaya Katıl'), matching: find.byType(FilledButton)),
      );
      expect(button.onPressed, isNull);
    });
  });
}

/// Kamera yerine test akışından kod üreten görünüm.
class _FakeCamera extends StatefulWidget {
  const _FakeCamera({required this.codes, required this.onCode});

  final Stream<String> codes;
  final ValueChanged<String> onCode;

  @override
  State<_FakeCamera> createState() => _FakeCameraState();
}

class _FakeCameraState extends State<_FakeCamera> {
  StreamSubscription<String>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.codes.listen(widget.onCode);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const ColoredBox(color: Colors.black);
}
