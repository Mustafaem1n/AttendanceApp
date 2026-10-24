import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yoklama/core/api_error.dart';
import 'package:yoklama/features/accounts/accounts_repository.dart';
import 'package:yoklama/features/auth/user.dart';
import 'package:yoklama/features/courses/models.dart';

import '../fakes.dart';
import '../helpers.dart';

class FakeAccountsRepository extends AccountsRepository {
  FakeAccountsRepository() : super(Dio());

  List<AppUser> users = [];
  final calls = <String>[];
  ApiException? failWith;

  @override
  Future<String> resetPassword(int userId) async {
    if (failWith != null) throw failWith!;
    calls.add('reset:$userId');
    return 'k7mp-2xqa-9wtc';
  }

  @override
  Future<List<AppUser>> search(String query, {UserRole? role}) async {
    calls.add('search:$query:${role?.value}');
    final q = query.toLowerCase();
    return [
      for (final u in users)
        if ((role == null || u.role == role) &&
            ('${u.fullName} ${u.email} ${u.studentNo}'.toLowerCase().contains(q)))
          u,
    ];
  }

  @override
  Future<void> deleteStudent(int userId) async {
    calls.add('delete:$userId');
    users = [
      for (final u in users)
        if (u.id != userId) u,
    ];
  }

  @override
  Future<AppUser> setActive(int userId, {required bool active}) async {
    calls.add('active:$userId:$active');
    users = [
      for (final u in users)
        u.id == userId
            ? AppUser(
                id: u.id,
                role: u.role,
                firstName: u.firstName,
                lastName: u.lastName,
                email: u.email,
                studentNo: u.studentNo,
                isActive: active,
              )
            : u,
    ];
    return users.firstWhere((u) => u.id == userId);
  }
}

AppUser user(int id, String first, String last, UserRole role, {bool active = true}) => AppUser(
  id: id,
  role: role,
  firstName: first,
  lastName: last,
  email: '${first.toLowerCase()}@uni.edu.tr',
  studentNo: role == UserRole.student ? '2026000$id' : null,
  isActive: active,
);

Future<void> expectTemporaryPasswordShown(WidgetTester tester, String name) async {
  await tester.tap(find.text('Şifreyi sıfırla').last);
  await tester.pumpAndSettle();
  expect(find.text('$name için geçici şifre oluşturulsun mu?'), findsOneWidget);
  await tester.tap(find.widgetWithText(FilledButton, 'Şifreyi sıfırla'));
  await tester.pumpAndSettle();
  expect(find.text('Geçici şifre'), findsOneWidget);
  expect(find.text('k7mp-2xqa-9wtc'), findsOneWidget);
  String? copied;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (
    call,
  ) async {
    if (call.method == 'Clipboard.setData') {
      copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
    }
    return null;
  });
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  await tester.tap(find.text('Kopyala'));
  await tester.pumpAndSettle();
  expect(copied, 'k7mp-2xqa-9wtc');
  expect(find.text('Kopyalandı'), findsOneWidget);
  await tester.tap(find.widgetWithText(FilledButton, 'Tamam'));
  await tester.pumpAndSettle();
  expect(find.text('Geçici şifre'), findsNothing);
}

void main() {
  testWidgets('Öğretmen, şubesindeki öğrencinin şifresini sıfırlar', (tester) async {
    setScreenSize(tester, height: 1200);
    final courses = FakeCoursesRepository()
      ..courses = [
        Course(
          id: 1,
          code: 'MAT101',
          name: 'Matematik I',
          absenceLimit: 4,
          sections: [
            Section(id: 10, name: '1', slots: [slotOf(1, 9, 12)], studentCount: 1),
          ],
        ),
      ]
      ..sectionStudents = [
        SectionStudent(
          enrollmentId: 5,
          studentId: 42,
          firstName: 'Unutkan',
          lastName: 'Öğrenci',
          email: 'unutkan@ogr.uni.edu.tr',
          studentNo: '20260042',
          attendance: summaryOf(),
        ),
      ];
    final accounts = FakeAccountsRepository();
    final auth = await pumpApp(
      tester,
      courses: courses,
      overrides: [accountsRepositoryProvider.overrideWithValue(accounts)],
    );
    await loginAs(tester, auth, UserRole.admin);
    await tester.tap(find.text('Matematik I'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 öğrenci'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PopupMenuButton<void>));
    await tester.pumpAndSettle();
    await expectTemporaryPasswordShown(tester, 'Unutkan Öğrenci');
    expect(accounts.calls, ['reset:42']);
  });

  group('Super admin: Kullanıcılar', () {
    Future<FakeAccountsRepository> openUsers(WidgetTester tester) async {
      setScreenSize(tester, height: 1000);
      final accounts = FakeAccountsRepository()
        ..users = [
          user(1, 'Ayşe', 'Yılmaz', UserRole.superAdmin),
          user(2, 'Mehmet', 'Hoca', UserRole.admin),
          user(3, 'Can', 'Öğrenci', UserRole.student),
          user(4, 'Ece', 'Kapalı', UserRole.student, active: false),
        ];
      final auth = await pumpApp(
        tester,
        overrides: [accountsRepositoryProvider.overrideWithValue(accounts)],
      );
      await loginAs(tester, auth, UserRole.superAdmin);
      await tester.tap(find.text('Kullanıcılar'));
      await tester.pumpAndSettle();
      return accounts;
    }

    testWidgets('Arama ve rol filtresi', (tester) async {
      final accounts = await openUsers(tester);
      expect(find.text('Mehmet Hoca'), findsOneWidget);
      expect(find.text('Devre dışı'), findsOneWidget); // Ece

      await tester.enterText(find.byType(TextField), 'can');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Can Öğrenci'), findsOneWidget);
      expect(find.text('Mehmet Hoca'), findsNothing);

      await tester.enterText(find.byType(TextField), '');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Öğretmen'));
      await tester.pumpAndSettle();
      expect(find.text('Mehmet Hoca'), findsOneWidget);
      expect(find.text('Can Öğrenci'), findsNothing);
      expect(accounts.calls.last, 'search::admin');

      await tester.enterText(find.byType(TextField), 'yok-böyle-biri');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Eşleşen kullanıcı yok.'), findsOneWidget);
    });

    testWidgets('Hesabı devre dışı bırakma, etkinleştirme ve şifre sıfırlama', (tester) async {
      final accounts = await openUsers(tester);
      Finder menuOf(String name) => find.descendant(
        of: find.widgetWithText(ListTile, name),
        matching: find.byType(PopupMenuButton<String>),
      );

      // Devre dışı bırak (onaylı)
      await tester.tap(menuOf('Can Öğrenci'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hesabı devre dışı bırak'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Can Öğrenci giriş yapamayacak'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Hesabı devre dışı bırak'));
      await tester.pumpAndSettle();
      expect(accounts.calls, contains('active:3:false'));
      expect(find.text('Hesap devre dışı bırakıldı'), findsOneWidget);
      expect(find.text('Devre dışı'), findsNWidgets(2));

      // Etkinleştir (onaysız)
      await tester.tap(menuOf('Ece Kapalı'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hesabı etkinleştir'));
      await tester.pumpAndSettle();
      expect(accounts.calls, contains('active:4:true'));
      expect(find.text('Devre dışı'), findsOneWidget);

      // Öğretmenin şifresini sıfırla
      await tester.tap(menuOf('Mehmet Hoca'));
      await tester.pumpAndSettle();
      await expectTemporaryPasswordShown(tester, 'Mehmet Hoca');
      expect(accounts.calls, contains('reset:2'));

      // Öğretmenin menüsünde silme yok; öğrencininkinde var (onaylı)
      await tester.tap(menuOf('Mehmet Hoca'));
      await tester.pumpAndSettle();
      expect(find.text('Öğrenciyi sil'), findsNothing);
      await tester.tapAt(Offset.zero); // menüyü kapat
      await tester.pumpAndSettle();

      await tester.tap(menuOf('Ece Kapalı'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Öğrenciyi sil'));
      await tester.pumpAndSettle();
      expect(find.text('Ece Kapalı kalıcı olarak silinsin mi?'), findsOneWidget);
      // Vazgeçilirse silinmez
      await tester.tap(find.widgetWithText(TextButton, 'Vazgeç'));
      await tester.pumpAndSettle();
      expect(accounts.calls.where((c) => c.startsWith('delete')), isEmpty);

      await tester.tap(menuOf('Ece Kapalı'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Öğrenciyi sil'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Öğrenciyi sil'));
      await tester.pumpAndSettle();
      expect(accounts.calls, contains('delete:4'));
      expect(find.text('Öğrenci silindi'), findsOneWidget);
      expect(find.text('Ece Kapalı'), findsNothing);

      // Kendi hesabı: sunucu hatası gösterilir
      accounts.failWith = const ApiException('CANNOT_MANAGE_SELF', statusCode: 400);
      await tester.tap(menuOf('Ayşe Yılmaz'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Şifreyi sıfırla').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Şifreyi sıfırla'));
      await tester.pumpAndSettle();
      expect(find.text("Kendi hesabın için Profil'i kullan."), findsOneWidget);
    });
  });
}
