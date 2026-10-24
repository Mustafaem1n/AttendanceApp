import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../auth/user.dart';

/// Hesap yönetimi: şifre sıfırlama (öğretmen: kendi öğrencileri, super admin: herkes),
/// kullanıcı arama ve hesabı devre dışı bırakma (super admin).
class AccountsRepository {
  AccountsRepository(this._dio);

  final Dio _dio;

  /// Geçici şifreyi döner (yalnızca bir kez gösterilir).
  Future<String> resetPassword(int userId) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>('/admin/users/$userId/reset-password');
    return res.data!['temporary_password'] as String;
  });

  Future<List<AppUser>> search(String query, {UserRole? role}) => guardApi(() async {
    final res = await _dio.get<List<dynamic>>(
      '/super/users',
      queryParameters: {if (query.isNotEmpty) 'q': query, 'role': ?role?.value},
    );
    return [for (final u in res.data!) AppUser.fromJson(u as Map<String, dynamic>)];
  });

  Future<AppUser> setActive(int userId, {required bool active}) => guardApi(() async {
    final res = await _dio.put<Map<String, dynamic>>(
      '/super/users/$userId/active',
      data: {'is_active': active},
    );
    return AppUser.fromJson(res.data!);
  });
}

final accountsRepositoryProvider = Provider<AccountsRepository>(
  (ref) => AccountsRepository(ref.watch(dioProvider)),
);
