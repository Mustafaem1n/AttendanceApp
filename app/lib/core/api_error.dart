import 'package:dio/dio.dart';

/// Sunucunun `{"error": {"code", "message", "details"}}` gövdesi.
class ApiException implements Exception {
  const ApiException(this.code, {this.statusCode, this.message, this.details = const {}});

  /// Ağ hatası, zaman aşımı vb. için kullanılan kod.
  static const network = 'NETWORK_ERROR';
  static const unknown = 'UNKNOWN_ERROR';

  final String code;
  final int? statusCode;
  final String? message;
  final Map<String, dynamic> details;

  factory ApiException.fromDio(DioException e) {
    final data = e.response?.data;
    if (data is Map && data['error'] is Map) {
      final error = data['error'] as Map;
      final details = error['details'];
      return ApiException(
        error['code'] as String? ?? unknown,
        statusCode: e.response?.statusCode,
        message: error['message'] as String?,
        details: details is Map<String, dynamic> ? details : const {},
      );
    }
    if (e.response == null) return ApiException(network, message: e.message);
    return ApiException(unknown, statusCode: e.response?.statusCode, message: e.message);
  }

  @override
  String toString() => 'ApiException($code, $statusCode, $message)';
}

/// Dio hatalarını [ApiException]'a çevirir.
Future<T> guardApi<T>(Future<T> Function() request) async {
  try {
    return await request();
  } on DioException catch (e) {
    throw ApiException.fromDio(e);
  }
}

extension DioErrorCode on DioException {
  String? get apiCode {
    final data = response?.data;
    if (data is Map && data['error'] is Map) return (data['error'] as Map)['code'] as String?;
    return null;
  }
}
