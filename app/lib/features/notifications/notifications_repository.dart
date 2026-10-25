import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../../core/storage.dart';

/// Bildirim kutusundaki bir bildirim (sunucuda kullanıcının dilinde üretilir).
class InboxItem {
  const InboxItem({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.data,
    required this.createdAt,
  });

  final int id;
  final String type;
  final String title;
  final String body;

  /// Dokununca gidilecek ekran için (push bildirimiyle aynı veri).
  final Map<String, String> data;
  final DateTime createdAt;

  factory InboxItem.fromJson(Map<String, dynamic> json) => InboxItem(
    id: json['id'] as int,
    type: json['type'] as String,
    title: json['title'] as String,
    body: json['body'] as String,
    data: {for (final e in (json['data'] as Map<String, dynamic>).entries) e.key: '${e.value}'},
    createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
  );
}

class NotificationsRepository {
  NotificationsRepository(this._dio);

  final Dio _dio;

  Future<List<InboxItem>> inbox() => guardApi(() async {
    final res = await _dio.get<List<dynamic>>('/me/notifications');
    return [for (final n in res.data!) InboxItem.fromJson(n as Map<String, dynamic>)];
  });
}

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => NotificationsRepository(ref.watch(dioProvider)),
);

final inboxProvider = FutureProvider.autoDispose<List<InboxItem>>(
  (ref) => ref.watch(notificationsRepositoryProvider).inbox(),
);

/// Son görülen bildirim (cihazda saklanır): bundan yenileri "okunmamış".
class LastSeenNotification extends Notifier<int> {
  static const key = 'notifications_last_seen';

  @override
  int build() => ref.watch(sharedPreferencesProvider).getInt(key) ?? 0;

  Future<void> markSeen(int id) async {
    if (id <= state) return;
    await ref.read(sharedPreferencesProvider).setInt(key, id);
    state = id;
  }
}

final lastSeenNotificationProvider = NotifierProvider<LastSeenNotification, int>(
  LastSeenNotification.new,
);

final unreadNotificationsProvider = Provider.autoDispose<int>((ref) {
  final seen = ref.watch(lastSeenNotificationProvider);
  final items = ref.watch(inboxProvider).value ?? const [];
  return items.where((n) => n.id > seen).length;
});
