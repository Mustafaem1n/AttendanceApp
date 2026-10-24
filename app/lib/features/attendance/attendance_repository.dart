import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../../core/config.dart';
import '../../core/token_store.dart';
import '../absence/models.dart';
import 'models.dart';

class AttendanceRepository {
  AttendanceRepository(this._dio);

  final Dio _dio;

  Future<SuggestResult> suggest() => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>('/admin/sessions/suggest');
    return SuggestResult.fromJson(res.data!);
  });

  Future<SessionDetail> start(int sectionId, int durationMin) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/admin/sessions',
      data: {'section_id': sectionId, 'duration_min': durationMin},
    );
    return SessionDetail.fromJson(res.data!);
  });

  Future<SessionDetail> get(int id) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>('/admin/sessions/$id');
    return SessionDetail.fromJson(res.data!);
  });

  Future<SessionDetail> close(int id) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>('/admin/sessions/$id/close');
    return SessionDetail.fromJson(res.data!);
  });

  /// Açık yoklamanın süresini uzatır (toplam en fazla 4 saat).
  Future<SessionDetail> extend(int id, int minutes) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/admin/sessions/$id/extend',
      data: {'minutes': minutes},
    );
    return SessionDetail.fromJson(res.data!);
  });

  /// Yoklama sürerken öğrenciyi elle "Geldi" işaretler.
  Future<Participant> markPresent(int sessionId, int studentId) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/admin/sessions/$sessionId/mark-present',
      data: {'student_id': studentId},
    );
    return Participant.fromJson(res.data!);
  });

  Future<List<SessionSummary>> sectionSessions(int sectionId) => guardApi(() async {
    final res = await _dio.get<List<dynamic>>('/admin/sections/$sectionId/sessions');
    return [for (final s in res.data!) SessionSummary.fromJson(s as Map<String, dynamic>)];
  });

  Future<List<RosterEntry>> records(int sessionId) => guardApi(() async {
    final res = await _dio.get<List<dynamic>>('/admin/sessions/$sessionId/records');
    return [for (final r in res.data!) RosterEntry.fromJson(r as Map<String, dynamic>)];
  });

  /// Geldi ↔ Gelmedi (audit'li).
  Future<RosterEntry> setPresent(int recordId, {required bool present}) => guardApi(() async {
    final res = await _dio.patch<Map<String, dynamic>>(
      '/admin/records/$recordId',
      data: {'status': present ? 'present' : 'absent'},
    );
    return RosterEntry.fromJson(res.data!);
  });

  Future<ScanResult> scan(String payload) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/attendance/scan',
      data: {'qr_payload': payload},
    );
    return ScanResult.fromJson(res.data!);
  });

  Future<ActiveSession?> activeSession() => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>?>('/me/active-session');
    return res.data == null ? null : ActiveSession.fromJson(res.data!);
  });
}

final attendanceRepositoryProvider = Provider<AttendanceRepository>(
  (ref) => AttendanceRepository(ref.watch(dioProvider)),
);

final suggestProvider = FutureProvider.autoDispose<SuggestResult>(
  (ref) => ref.watch(attendanceRepositoryProvider).suggest(),
);

final sectionSessionsProvider = FutureProvider.autoDispose.family<List<SessionSummary>, int>(
  (ref, sectionId) => ref.watch(attendanceRepositoryProvider).sectionSessions(sectionId),
);

final sessionRecordsProvider = FutureProvider.autoDispose.family<List<RosterEntry>, int>(
  (ref, sessionId) => ref.watch(attendanceRepositoryProvider).records(sessionId),
);

final activeSessionProvider = FutureProvider.autoDispose<ActiveSession?>(
  (ref) => ref.watch(attendanceRepositoryProvider).activeSession(),
);

/// Öğretmenin QR ekranındaki canlı olay akışı (WebSocket `/ws/sessions/{id}`).
/// Olaylar: `snapshot`, `scan`, `closed`. Bağlantı koparsa akış hata/bitişle sonlanır.
typedef SessionFeed = Stream<Map<String, dynamic>> Function(int sessionId);

final sessionFeedProvider = Provider<SessionFeed>((ref) {
  final tokens = ref.watch(tokenStoreProvider);
  return (sessionId) async* {
    final base = Uri.parse(AppConfig.apiBaseUrl);
    final uri = base.replace(
      scheme: base.scheme == 'https' ? 'wss' : 'ws',
      path: '${base.path}/ws/sessions/$sessionId',
      queryParameters: {'token': await tokens.accessToken ?? ''},
    );
    final channel = WebSocketChannel.connect(uri);
    try {
      await channel.ready;
      await for (final message in channel.stream) {
        yield jsonDecode(message as String) as Map<String, dynamic>;
      }
    } finally {
      unawaited(channel.sink.close());
    }
  };
});
