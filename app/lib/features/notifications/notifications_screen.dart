import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/push/notification_routes.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../auth/auth_controller.dart';
import 'notifications_repository.dart';

/// Bildirim kutusu: yoklama başlangıçları, devamsızlık uyarıları, talep sonuçları.
/// Push kapalıyken (Firebase yok) ya da bildirim kaçırıldığında da görülür.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  /// Ekran açıldığında okunmamış olanlar (vurgu için; açılınca hepsi görüldü sayılır).
  int? _seenBefore;

  static IconData _icon(String type) => switch (type) {
    'session_started' => Icons.qr_code_2_rounded,
    'absence_one_left' || 'absence_exceeded' => Icons.warning_amber_rounded,
    'device_request' => Icons.phonelink_setup_outlined,
    'device_request_approved' => Icons.check_circle_outline,
    'device_request_rejected' => Icons.cancel_outlined,
    _ => Icons.notifications_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final inbox = ref.watch(inboxProvider);
    final format = DateFormat.MMMd(l10n.localeName).add_Hm();

    // Liste geldiğinde: önceki "son görülen"i hatırla (vurgu), en yeniyi görüldü işaretle
    final items = inbox.value;
    if (items != null && items.isNotEmpty) {
      _seenBefore ??= ref.read(lastSeenNotificationProvider);
      final newest = items.first.id;
      if (newest > ref.read(lastSeenNotificationProvider)) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => unawaited(ref.read(lastSeenNotificationProvider.notifier).markSeen(newest)),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.notificationsTitle)),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(inboxProvider.future),
        child: AsyncView(
          value: inbox,
          onRetry: () => ref.invalidate(inboxProvider),
          data: (list) => list.isEmpty
              ? ListView(
                  children: [
                    EmptyState(
                      icon: Icons.notifications_none_rounded,
                      message: l10n.notificationsEmpty,
                      hint: l10n.notificationsHint,
                    ),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
                  itemBuilder: (context, i) {
                    final n = list[i];
                    final unread = n.id > (_seenBefore ?? 1 << 62);
                    final path = pathForNotification({
                      ...n.data,
                      'type': n.type,
                    }, ref.read(authControllerProvider).value);
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: unread
                            ? theme.colorScheme.primaryContainer
                            : theme.colorScheme.surfaceContainerHigh,
                        child: Icon(
                          _icon(n.type),
                          color: unread ? theme.colorScheme.primary : null,
                        ),
                      ),
                      title: Text(
                        n.title,
                        style: unread ? const TextStyle(fontWeight: FontWeight.w600) : null,
                      ),
                      subtitle: Text(n.body),
                      trailing: Text(format.format(n.createdAt), style: theme.textTheme.labelSmall),
                      onTap: path == null ? null : () => context.push(path),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

/// Uygulama çubuğundaki zil: okunmamış bildirim sayısı. Ara ara yenilenir.
class NotificationBell extends ConsumerStatefulWidget {
  const NotificationBell({super.key});

  static const refreshEvery = Duration(minutes: 1);

  @override
  ConsumerState<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends ConsumerState<NotificationBell> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(NotificationBell.refreshEvery, (_) => ref.invalidate(inboxProvider));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final unread = ref.watch(unreadNotificationsProvider);
    return IconButton(
      tooltip: l10n.notificationsTitle,
      onPressed: () async {
        await context.push('/notifications');
        ref.invalidate(inboxProvider);
      },
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text(unread > 9 ? '9+' : '$unread'),
        child: Icon(unread > 0 ? Icons.notifications_active : Icons.notifications_none_rounded),
      ),
    );
  }
}
