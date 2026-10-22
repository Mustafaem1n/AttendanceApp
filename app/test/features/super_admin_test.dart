import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yoklama/core/api_error.dart';
import 'package:yoklama/features/auth/user.dart';
import 'package:yoklama/features/super_admin/teachers_screen.dart';

import '../fakes.dart';
import '../helpers.dart';

class FakeTeachersRepository extends TeachersRepository {
  FakeTeachersRepository() : super(Dio());

  final teachers = <AppUser>[];
  ApiException? failWith;

  @override
  Future<List<AppUser>> list() async => List.of(teachers);

  @override
  Future<AppUser> create({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  }) async {
    if (failWith != null) throw failWith!;
    final user = AppUser(
      id: teachers.length + 10,
      role: UserRole.admin,
      firstName: firstName,
      lastName: lastName,
      email: email,
    );
    teachers.add(user);
    return user;
  }
}

Future<void> openSuperAdminPage(
  WidgetTester tester,
  String title, {
  FakeTermsRepository? terms,
  FakeTeachersRepository? teachers,
}) async {
  setScreenSize(tester);
  final auth = await pumpApp(
    tester,
    terms: terms,
    overrides: [if (teachers != null) teachersRepositoryProvider.overrideWithValue(teachers)],
  );
  await loginAs(tester, auth, UserRole.superAdmin);
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
}

void main() {
  group('Dönemler', () {
    testWidgets('Yeni dönem: zorunlu alanlar, tarih seçimi ve kaydetme', (tester) async {
      final terms = FakeTermsRepository(activeTerm: testTerm);
      await openSuperAdminPage(tester, 'Dönemler', terms: terms);
      expect(find.text('2026-2027 Güz'), findsOneWidget);
      expect(find.text('Aktif'), findsOneWidget);

      await tester.tap(find.text('Yeni dönem'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Bu alan zorunlu'), findsOneWidget);
      expect(terms.saved, isEmpty);

      await tester.enterText(find.byType(TextFormField), '2026-2027 Bahar');
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pumpAndSettle();
      // Tarihler seçilmeden kaydedilmez
      expect(find.text('Bu alan zorunlu'), findsOneWidget);
      expect(terms.saved, isEmpty);

      Future<void> pickDay(String label, String day) async {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.text(day).last);
        await tester.tap(find.text('Tamam'));
        await tester.pumpAndSettle();
      }

      // Bitiş, başlangıçtan önce olamaz
      await pickDay('Başlangıç tarihi', '20');
      await pickDay('Bitiş tarihi', '10');
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Bitiş tarihi başlangıçtan sonra olmalı'), findsOneWidget);
      expect(terms.saved, isEmpty);

      await pickDay('Bitiş tarihi', '25');
      await tester.tap(find.text('Aktif dönem yap')); // aktif yapma
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pumpAndSettle();
      expect(
        terms.saved.single,
        matches(RegExp(r'^create:2026-2027 Bahar:\d+-\d+-20:\d+-\d+-25:false$')),
      );
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('2026-2027 Bahar'), findsOneWidget);
    });

    testWidgets('Var olan dönem düzenlenir', (tester) async {
      final terms = FakeTermsRepository(activeTerm: testTerm);
      await openSuperAdminPage(tester, 'Dönemler', terms: terms);

      await tester.tap(find.text('2026-2027 Güz'));
      await tester.pumpAndSettle();
      expect(find.text('Dönemi düzenle'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), '2026-2027 Güz Dönemi');
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pumpAndSettle();
      expect(terms.saved, ['update:1:2026-2027 Güz Dönemi:2026-9-21:2027-1-15:true']);
      expect(find.text('2026-2027 Güz Dönemi'), findsOneWidget);
    });
  });

  group('Öğretmenler', () {
    testWidgets('Öğretmen hesabı oluşturma ve doğrulamalar', (tester) async {
      final teachers = FakeTeachersRepository();
      await openSuperAdminPage(tester, 'Öğretmenler', teachers: teachers);
      expect(find.text('Henüz öğretmen hesabı yok.'), findsOneWidget);

      await tester.tap(find.text('Yeni öğretmen'));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(fields.at(0), 'Mehmet');
      await tester.enterText(fields.at(1), 'Hoca');
      await tester.enterText(fields.at(2), 'gecersiz-eposta');
      await tester.enterText(fields.at(3), 'kisa');
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Geçerli bir e-posta gir'), findsOneWidget);
      expect(teachers.teachers, isEmpty);

      // Sunucu hatası diyalogda gösterilir
      await tester.enterText(fields.at(2), 'mehmet@uni.edu.tr');
      await tester.enterText(fields.at(3), 'gecici-sifre-1');
      teachers.failWith = const ApiException('EMAIL_TAKEN', statusCode: 409);
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Bu e-posta ile kayıtlı bir hesap var.'), findsOneWidget);

      teachers.failWith = null;
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Öğretmen hesabı oluşturuldu'), findsOneWidget);
      expect(find.text('Mehmet Hoca'), findsOneWidget);
      expect(find.text('mehmet@uni.edu.tr'), findsOneWidget);
    });
  });
}
