import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../core/api_error.dart';
import 'models.dart';

class TermsRepository {
  TermsRepository(this._dio);

  final Dio _dio;
  static final _day = DateFormat('yyyy-MM-dd');

  Future<Term?> active() => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>?>('/terms/active');
    return res.data == null ? null : Term.fromJson(res.data!);
  });

  Future<List<Term>> list() => guardApi(() async {
    final res = await _dio.get<List<dynamic>>('/admin/terms');
    return [for (final t in res.data!) Term.fromJson(t as Map<String, dynamic>)];
  });

  Map<String, dynamic> _body(String name, DateTime start, DateTime end, bool active) => {
    'name': name,
    'start_date': _day.format(start),
    'end_date': _day.format(end),
    'is_active': active,
  };

  Future<Term> create(String name, DateTime start, DateTime end, {required bool active}) =>
      guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/admin/terms',
          data: _body(name, start, end, active),
        );
        return Term.fromJson(res.data!);
      });

  Future<Term> update(int id, String name, DateTime start, DateTime end, {required bool active}) =>
      guardApi(() async {
        final res = await _dio.put<Map<String, dynamic>>(
          '/admin/terms/$id',
          data: _body(name, start, end, active),
        );
        return Term.fromJson(res.data!);
      });
}

final termsRepositoryProvider = Provider<TermsRepository>(
  (ref) => TermsRepository(ref.watch(dioProvider)),
);

final activeTermProvider = FutureProvider.autoDispose<Term?>(
  (ref) => ref.watch(termsRepositoryProvider).active(),
);

final termsProvider = FutureProvider.autoDispose<List<Term>>(
  (ref) => ref.watch(termsRepositoryProvider).list(),
);
