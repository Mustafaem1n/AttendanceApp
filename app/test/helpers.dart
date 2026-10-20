import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yoklama/app.dart';
import 'package:yoklama/core/api_error.dart';
import 'package:yoklama/core/device_identity.dart';
import 'package:yoklama/core/storage.dart';
import 'package:yoklama/features/auth/auth_repository.dart';
import 'package:yoklama/features/auth/user.dart';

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
  Future<void> logout(String refreshToken) async => calls.add('logout');
}

Future<FakeAuthRepository> pumpApp(
  WidgetTester tester, {
  List<Override> overrides = const [],
  Map<String, String> secureValues = const {},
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
        ...overrides,
      ],
      child: const YoklamaApp(),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}
