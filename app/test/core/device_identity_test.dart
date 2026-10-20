import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yoklama/core/device_identity.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const secure = FlutterSecureStorage();

  test('install_id bir kez üretilir ve sonraki açılışlarda korunur', () async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final first = await DeviceIdentityService.load(secure, prefs);
    final second = await DeviceIdentityService.load(secure, prefs);

    expect(first.installId, hasLength(36));
    expect(second.installId, first.installId);
  });

  test('Yeni kurulumda (first-run) eski Keychain kayıtları silinir', () async {
    // iOS: uygulama silinince SharedPreferences gider ama Keychain kalır.
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({
      'install_id': 'eski-kurulum',
      'refresh_token': 'eski-token',
    });
    final prefs = await SharedPreferences.getInstance();

    final identity = await DeviceIdentityService.load(secure, prefs);

    expect(identity.installId, isNot('eski-kurulum'));
    expect(await secure.read(key: 'refresh_token'), isNull);
  });
}
