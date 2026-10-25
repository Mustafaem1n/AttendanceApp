import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yoklama/app.dart';
import 'package:yoklama/core/api_error.dart';
import 'package:yoklama/core/device_identity.dart';
import 'package:yoklama/core/push/push_repository.dart';
import 'package:yoklama/core/push/push_service.dart';
import 'package:yoklama/core/reminders.dart';
import 'package:yoklama/core/shortcuts.dart';
import 'package:yoklama/features/notifications/notifications_repository.dart';
import 'package:yoklama/core/storage.dart';
import 'package:yoklama/core/feedback.dart';
import 'package:yoklama/features/attendance/attendance_repository.dart';
import 'package:yoklama/features/auth/auth_repository.dart';
import 'package:yoklama/features/auth/user.dart';
import 'package:yoklama/features/profile/profile_repository.dart';
import 'package:yoklama/features/courses/terms_repository.dart';
import 'package:yoklama/features/student/student_repository.dart';
import 'package:yoklama/features/teacher/courses_repository.dart';

import 'fakes.dart';

const testIdentity = DeviceIdentity(
  installId: 'install-test-0001',
  hardwareId: 'hw-test',
  platform: 'android',
  model: 'Test Phone',
);

AppUser testUser(UserRole role) => AppUser(
  id: 1,
  role: role,
  firstName: 'Ayşe',
  lastName: 'Yılmaz',
  email: 'ayse@uni.edu.tr',
  studentNo: role == UserRole.student ? '20261234' : null,
);

/// Ağ yerine önceden belirlenmiş yanıtlar/hatalar döner.
class FakeAuthRepository extends AuthRepository {
  FakeAuthRepository() : super(Dio(), testIdentity);

  Object? loginResult;
  final calls = <String>[];

  @override
  Future<LoginResult> login(String identifier, String password) async {
    calls.add('login:$identifier');
    final result = loginResult;
    if (result is ApiException) throw result;
    return LoginResult(result! as AppUser, 'access', 'refresh');
  }

  @override
  Future<AppUser> me() async => throw const ApiException('TOKEN_INVALID', statusCode: 401);

  @override
  Future<void> logout(String refreshToken, {String? fcmToken}) async =>
      calls.add(fcmToken == null ? 'logout' : 'logout:$fcmToken');
}

Future<FakeAuthRepository> pumpApp(
  WidgetTester tester, {
  List<Override> overrides = const [],
  Map<String, String> secureValues = const {},
  FakeTermsRepository? terms,
  FakeCoursesRepository? courses,
  FakeStudentRepository? student,
  FakeAttendanceRepository? attendance,
  FakeProfileRepository? profile,
  FakePushService? push,
  FakePushRepository? pushRepo,
  FakeShortcuts? shortcuts,
  FakeReminderService? reminders,
  FakeNotificationsRepository? notifications,
}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({'locale': 'tr'});
  FlutterSecureStorage.setMockInitialValues(Map.of(secureValues));
  final prefs = await SharedPreferences.getInstance();
  final repo = FakeAuthRepository();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        deviceIdentityProvider.overrideWithValue(testIdentity),
        authRepositoryProvider.overrideWithValue(repo),
        // Testler ağa çıkmaz: verilmeyen depolar için varsayılan sahteleri kullan.
        termsRepositoryProvider.overrideWithValue(
          terms ?? FakeTermsRepository(activeTerm: testTerm),
        ),
        coursesRepositoryProvider.overrideWithValue(courses ?? FakeCoursesRepository()),
        studentRepositoryProvider.overrideWithValue(student ?? FakeStudentRepository()),
        attendanceRepositoryProvider.overrideWithValue(attendance ?? FakeAttendanceRepository()),
        profileRepositoryProvider.overrideWithValue(profile ?? FakeProfileRepository()),
        pushServiceProvider.overrideWithValue(push ?? FakePushService()),
        pushRepositoryProvider.overrideWithValue(pushRepo ?? FakePushRepository()),
        shortcutServiceProvider.overrideWithValue(shortcuts ?? FakeShortcuts()),
        reminderServiceProvider.overrideWithValue(reminders ?? FakeReminderService()),
        notificationsRepositoryProvider.overrideWithValue(
          notifications ?? FakeNotificationsRepository(),
        ),
        scanFeedbackProvider.overrideWithValue(SilentFeedback()),
        ...overrides,
      ],
      child: const YoklamaApp(),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// Telefon (360x800 dp) veya geniş ekran boyutu.
void setScreenSize(WidgetTester tester, {double width = 360, double height = 800}) {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = Size(width * 3, height * 3);
  addTearDown(tester.view.reset);
}

Future<void> loginAs(WidgetTester tester, FakeAuthRepository auth, UserRole role) async {
  auth.loginResult = testUser(role);
  await tester.enterText(find.byType(TextFormField).at(0), 'ayse@uni.edu.tr');
  await tester.enterText(find.byType(TextFormField).at(1), 'sifre1234');
  await tester.tap(find.widgetWithText(FilledButton, 'Giriş Yap'));
  await tester.pumpAndSettle();
}

extension LogoutViaProfile on FakeAuthRepository {
  /// Profil sekmesi açıkken "Çıkış yap" → onay.
  Future<void> logoutViaProfile(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.widgetWithText(OutlinedButton, 'Çıkış yap'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Çıkış yap'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Çıkış yap'));
    await tester.pumpAndSettle();
  }
}
