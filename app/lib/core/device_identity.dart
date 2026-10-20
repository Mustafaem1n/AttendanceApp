import 'package:android_id/android_id.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// Cihaz kilidi için istemci kimliği (PLAN.md §5.2).
class DeviceIdentity {
  const DeviceIdentity({
    required this.installId,
    required this.platform,
    this.hardwareId,
    this.model,
  });

  /// Kurulum başına rastgele UUID; uygulama silinip yüklenince değişir.
  final String installId;

  /// İkincil parmak izi: ANDROID_ID / identifierForVendor. Web'de yok.
  final String? hardwareId;

  /// Sunucudaki `platform` enum'u: android | ios | web.
  final String platform;
  final String? model;

  Map<String, dynamic> toJson() => {
    'install_id': installId,
    'hardware_id': hardwareId,
    'platform': platform,
    'model': model,
  };
}

/// `main()` içinde [DeviceIdentityService.load] sonucuyla override edilir.
final deviceIdentityProvider = Provider<DeviceIdentity>(
  (ref) => throw UnimplementedError('deviceIdentityProvider override edilmedi'),
);

abstract final class DeviceIdentityService {
  static const _installIdKey = 'install_id';
  static const _firstRunKey = 'first_run_done';

  static Future<DeviceIdentity> load(FlutterSecureStorage secure, SharedPreferences prefs) async {
    // iOS Keychain uygulama silinince temizlenmez; SharedPreferences ise silinir.
    // Bayrak yoksa bu yeni bir kurulumdur → eski Keychain kayıtlarını (install_id, token) sil.
    if (!(prefs.getBool(_firstRunKey) ?? false)) {
      await secure.deleteAll();
      await prefs.setBool(_firstRunKey, true);
    }

    var installId = await secure.read(key: _installIdKey);
    if (installId == null) {
      installId = const Uuid().v4();
      await secure.write(key: _installIdKey, value: installId);
    }

    final (platform, hardwareId, model) = await _deviceInfo();
    return DeviceIdentity(
      installId: installId,
      hardwareId: hardwareId,
      platform: platform,
      model: model,
    );
  }

  static Future<(String, String?, String?)> _deviceInfo() async {
    final info = DeviceInfoPlugin();
    try {
      if (kIsWeb) {
        final web = await info.webBrowserInfo;
        return ('web', null, web.browserName.name);
      }
      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          final android = await info.androidInfo;
          final androidId = await const AndroidId().getId();
          return ('android', androidId, '${android.manufacturer} ${android.model}');
        case TargetPlatform.iOS:
          final ios = await info.iosInfo;
          return ('ios', ios.identifierForVendor, ios.modelName);
        default:
          return ('web', null, defaultTargetPlatform.name);
      }
    } on Exception {
      // Donanım bilgisi alınamazsa yalnızca install_id ile devam edilir.
      return (kIsWeb ? 'web' : defaultTargetPlatform.name, null, null);
    }
  }
}
