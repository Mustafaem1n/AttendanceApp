import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_error.dart';
import '../../core/storage.dart';
import '../../core/push/push_service.dart';
import '../../core/token_store.dart';
import '../device_request/device_request_repository.dart';
import 'auth_repository.dart';
import 'user.dart';

/// `null` = oturum yok.
final authControllerProvider = AsyncNotifierProvider<AuthController, AppUser?>(AuthController.new);

class AuthController extends AsyncNotifier<AppUser?> {
  static const _cachedUserKey = 'cached_user';

  TokenStore get _tokens => ref.read(tokenStoreProvider);
  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  Future<AppUser?> build() async {
    if (await _tokens.refreshToken == null) return null;
    try {
      final user = await _repo.me();
      await _cacheUser(user);
      return user;
    } on ApiException catch (e) {
      // Çevrimdışı açılış: son bilinen kullanıcıyla devam et.
      if (e.code == ApiException.network) return _cachedUser();
      await _clear();
      return null;
    }
  }

  /// Hata durumunda [ApiException] fırlatır (ör. `DEVICE_MISMATCH`); durum değişmez.
  Future<void> login(String identifier, String password) async {
    final result = await _repo.login(identifier.trim(), password);
    await _tokens.save(access: result.accessToken, refresh: result.refreshToken);
    await _cacheUser(result.user);
    // Bu cihaz artık bağlı; eski cihaz talebi takibine gerek yok.
    await ref.read(deviceRequestRepositoryProvider).clearToken();
    state = AsyncData(result.user);
  }

  Future<void> register({
    required String firstName,
    required String lastName,
    required String studentNo,
    required String email,
    required String password,
  }) async {
    await _repo.register(
      firstName: firstName.trim(),
      lastName: lastName.trim(),
      studentNo: studentNo.trim(),
      email: email.trim(),
      password: password,
    );
    await login(email, password);
  }

  /// Cihaz bağlantısı sunucuda korunur; yalnızca bu oturum kapanır.
  Future<void> logout() async {
    final refresh = await _tokens.refreshToken;
    if (refresh != null) {
      try {
        await _repo.logout(refresh, fcmToken: await ref.read(pushServiceProvider).currentToken());
      } on ApiException {
        // Sunucuya ulaşılamasa da yerel oturum kapatılır.
      }
    }
    await _clear();
    state = const AsyncData(null);
  }

  /// Profil değişikliği (ör. e-posta) sonrası güncel kullanıcı.
  Future<void> updateUser(AppUser user) async {
    await _cacheUser(user);
    state = AsyncData(user);
  }

  /// Interceptor token yenileyemediğinde çağırır.
  Future<void> sessionExpired() async {
    await _clear();
    state = const AsyncData(null);
  }

  Future<void> _clear() async {
    await _tokens.clear();
    await ref.read(sharedPreferencesProvider).remove(_cachedUserKey);
  }

  Future<void> _cacheUser(AppUser user) =>
      ref.read(sharedPreferencesProvider).setString(_cachedUserKey, jsonEncode(user.toJson()));

  AppUser? _cachedUser() {
    final raw = ref.read(sharedPreferencesProvider).getString(_cachedUserKey);
    return raw == null ? null : AppUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }
}
