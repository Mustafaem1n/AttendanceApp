import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/device_identity.dart';
import 'core/push/push_service.dart';
import 'core/storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final identity = await DeviceIdentityService.load(const FlutterSecureStorage(), prefs);
  // Firebase yapılandırılmamışsa sessiz servis döner; uygulama yine çalışır.
  final push = await PushService.create();
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        deviceIdentityProvider.overrideWithValue(identity),
        pushServiceProvider.overrideWithValue(push),
      ],
      child: const YoklamaApp(),
    ),
  );
}
