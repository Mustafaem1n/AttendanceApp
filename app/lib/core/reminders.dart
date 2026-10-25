import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../features/courses/models.dart';
import '../l10n/app_localizations.dart';
import '../shared/schedule/format.dart';
import 'storage.dart';
import 'push/push_service.dart';

/// Ders hatırlatıcıları: her ders saatinden 10 dk önce haftalık tekrarlanan yerel bildirim.
/// Firebase gerektirmez; telefon kapalıyken de çalışır (Android'de yeniden başlatmada kurulur).
abstract class ReminderService {
  /// Bildirime dokunulunca [onOpened] çağrılır (push ile aynı işleyici: veri → ekran).
  Future<void> init(NotificationOpened onOpened);

  /// Bildirim izni ister; verilmediyse `false`.
  Future<bool> requestPermission();

  /// Mevcut hatırlatıcıları siler, [entries] için yenilerini kurar.
  Future<void> schedule(List<ScheduleEntry> entries, AppLocalizations l10n);

  Future<void> cancelAll();

  static ReminderService create() => kIsWeb ? NoopReminderService() : LocalReminderService();
}

class NoopReminderService implements ReminderService {
  @override
  Future<void> init(NotificationOpened onOpened) async {}

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> schedule(List<ScheduleEntry> entries, AppLocalizations l10n) async {}

  @override
  Future<void> cancelAll() async {}
}

class LocalReminderService implements ReminderService {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Ders programı okulun saatine göredir; telefonun saat dilimi farklı olsa da doğru çalar.
  static const timeZone = 'Europe/Istanbul';
  static const minutesBefore = 10;

  /// Push bildirimleriyle çakışmasın diye bu aralıktaki kimlikler hatırlatıcılara ayrıldı.
  static const firstId = 100000;

  static const _channel = AndroidNotificationDetails(
    'class_reminders',
    'Ders hatırlatıcıları',
    importance: Importance.high,
    priority: Priority.high,
  );

  @override
  Future<void> init(NotificationOpened onOpened) async {
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        final payload = r.payload;
        if (payload == null) return;
        try {
          onOpened(jsonDecode(payload) as Map<String, dynamic>);
        } on FormatException {
          // yoksay
        }
      },
    );
    _ready = true;
  }

  @override
  Future<bool> requestPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? false;
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(alert: true, badge: true, sound: true) ?? false;
  }

  /// Bir sonraki "ders saati − 10 dk" anı (haftalık tekrarın başlangıcı).
  static tz.TZDateTime nextInstance(Slot slot, tz.TZDateTime now) {
    var day = tz.TZDateTime(now.location, now.year, now.month, now.day);
    // slot.weekday: 0 = Pazartesi; DateTime.weekday: 1 = Pazartesi
    while (day.weekday - 1 != slot.weekday) {
      day = day.add(const Duration(days: 1));
    }
    var at = tz.TZDateTime(
      now.location,
      day.year,
      day.month,
      day.day,
      slot.start.hour,
      slot.start.minute,
    ).subtract(const Duration(minutes: minutesBefore));
    if (!at.isAfter(now)) at = at.add(const Duration(days: 7));
    return at;
  }

  @override
  Future<void> schedule(List<ScheduleEntry> entries, AppLocalizations l10n) async {
    if (!_ready) return;
    await cancelAll();
    final location = tz.getLocation(timeZone);
    final now = tz.TZDateTime.now(location);
    for (final (i, e) in entries.indexed) {
      await _plugin.zonedSchedule(
        id: firstId + i,
        scheduledDate: nextInstance(e.slot, now),
        notificationDetails: const NotificationDetails(
          android: _channel,
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        title: l10n.reminderTitle(e.courseCode),
        body: l10n.reminderBody(
          timeRange(e.slot),
          [e.classroom, sectionLabel(l10n, e.sectionName)].nonNulls.join(' · '),
        ),
        payload: jsonEncode({'type': 'class_reminder', 'course_id': '${e.courseId}'}),
      );
    }
  }

  @override
  Future<void> cancelAll() async {
    if (!_ready) return;
    for (final p in await _plugin.pendingNotificationRequests()) {
      if (p.id >= firstId) await _plugin.cancel(id: p.id);
    }
  }
}

final reminderServiceProvider = Provider<ReminderService>((ref) => ReminderService.create());

/// Kullanıcının tercihi (cihazda saklanır). Varsayılan kapalı: izin istenmeden bildirim yok.
class RemindersEnabled extends Notifier<bool> {
  static const key = 'class_reminders';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(key) ?? false;

  Future<void> set(bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(key, value);
    state = value;
  }
}

final remindersEnabledProvider = NotifierProvider<RemindersEnabled, bool>(RemindersEnabled.new);

/// Tercihe göre hatırlatıcıları kurar veya siler (ders programı her değiştiğinde çağrılır).
Future<void> syncReminders(
  WidgetRef ref,
  List<ScheduleEntry>? entries,
  BuildContext context,
) async {
  final service = ref.read(reminderServiceProvider);
  if (!ref.read(remindersEnabledProvider) || entries == null) {
    await service.cancelAll();
    return;
  }
  await service.schedule(entries, AppLocalizations.of(context));
}
