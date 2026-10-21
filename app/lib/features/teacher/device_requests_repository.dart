import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../device_request/models.dart';

class AdminDeviceRequestsRepository {
  AdminDeviceRequestsRepository(this._dio);

  final Dio _dio;

  Future<List<AdminDeviceRequest>> list({DeviceRequestStatus? status}) => guardApi(() async {
    final res = await _dio.get<List<dynamic>>(
      '/admin/device-requests',
      queryParameters: {'status': ?status?.name},
    );
    return [
      for (final item in res.data!) AdminDeviceRequest.fromJson(item as Map<String, dynamic>),
    ];
  });

  Future<void> approve(int id) =>
      guardApi(() => _dio.post<void>('/admin/device-requests/$id/approve'));

  Future<void> reject(int id) =>
      guardApi(() => _dio.post<void>('/admin/device-requests/$id/reject'));
}

final adminDeviceRequestsRepositoryProvider = Provider<AdminDeviceRequestsRepository>(
  (ref) => AdminDeviceRequestsRepository(ref.watch(dioProvider)),
);

/// `null` = tümü.
final adminDeviceRequestsProvider = FutureProvider.autoDispose
    .family<List<AdminDeviceRequest>, DeviceRequestStatus?>(
      (ref, status) => ref.watch(adminDeviceRequestsRepositoryProvider).list(status: status),
    );

/// Ana sayfadaki rozet için.
final pendingDeviceRequestCountProvider = FutureProvider.autoDispose<int>((ref) async {
  final pending = await ref.watch(adminDeviceRequestsProvider(DeviceRequestStatus.pending).future);
  // Rozet yalnızca karar verilebilecek talepleri sayar (izin talebi → super admin)
  return pending.where((r) => r.canDecide).length;
});
