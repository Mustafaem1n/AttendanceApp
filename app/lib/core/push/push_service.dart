import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../firebase_options.dart';

typedef NotificationOpened = void Function(Map<String, dynamic> data);

/// Push bildirimleri (FCM). Firebase yapılandırılmamışsa [NoopPushService] kullanılır.
abstract class PushService {
  /// Bildirime dokunma (uygulama kapalı/arka planda/açıkken) için dinleyiciyi kurar.
  Future<void> init(NotificationOpened onOpened);

  /// İzin ister ve token döner; izin yoksa ya da desteklenmiyorsa `null`.
  Future<String?> enable();

  /// İzin istemeden mevcut token (çıkışta sunucudan silmek için).
  Future<String?> currentToken();

  Stream<String> get tokenRefresh;

  /// Firebase başlatılabildiyse gerçek servis, yoksa sessiz servis.
  static Future<PushService> create() async {
    if (kIsWeb) return NoopPushService(); // web push (VAPID) kapsam dışı
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      return FirebasePushService();
    } on Object catch (e) {
      debugPrint('Push bildirimleri kapalı: $e');
      return NoopPushService();
    }
  }
}

class NoopPushService implements PushService {
  @override
  Future<void> init(NotificationOpened onOpened) async {}

  @override
  Future<String?> enable() async => null;

  @override
  Future<String?> currentToken() async => null;

  @override
  Stream<String> get tokenRefresh => const Stream.empty();
}

class FirebasePushService implements PushService {
  final _messaging = FirebaseMessaging.instance;
  final _local = FlutterLocalNotificationsPlugin();

  static const _channel = AndroidNotificationChannel(
    'attendance', // AndroidManifest'teki default_notification_channel_id ile aynı
    'Attendance Control',
    importance: Importance.high,
  );

  @override
  Future<void> init(NotificationOpened onOpened) async {
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          // İzin girişten sonra enable() ile istenir
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) => _openPayload(r.payload, onOpened),
    );
    await _local
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);

    // Uygulama açıkken FCM bildirimi göstermez → yerel bildirimle göster
    FirebaseMessaging.onMessage.listen((m) {
      final n = m.notification;
      if (n == null) return;
      unawaited(
        _local.show(
          id: m.hashCode,
          title: n.title,
          body: n.body,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              _channel.id,
              _channel.name,
              importance: Importance.high,
              priority: Priority.high,
            ),
            iOS: const DarwinNotificationDetails(),
          ),
          payload: jsonEncode(m.data),
        ),
      );
    });
    FirebaseMessaging.onMessageOpenedApp.listen((m) => onOpened(m.data));
    final initial = await _messaging.getInitialMessage();
    if (initial != null) onOpened(initial.data);
    final launch = await _local.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _openPayload(launch!.notificationResponse?.payload, onOpened);
    }
  }

  void _openPayload(String? payload, NotificationOpened onOpened) {
    if (payload == null) return;
    try {
      onOpened(jsonDecode(payload) as Map<String, dynamic>);
    } on FormatException {
      // yoksay
    }
  }

  /// Son bildirilen Firebase kurulum kimliği (FID): sunucuya gönderilen hedef.
  String? _fid;

  @override
  Future<String?> enable() async {
    final settings = await _messaging.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) return null;
    try {
      final registered = _messaging.onRegistered.first;
      await _messaging.register();
      _fid = await registered.timeout(const Duration(seconds: 15));
    } on Object catch (e) {
      debugPrint('FCM kaydı başarısız: $e'); // ör. iOS'ta APNs henüz hazır değil
    }
    return _fid;
  }

  @override
  Future<String?> currentToken() async => _fid;

  @override
  Stream<String> get tokenRefresh => _messaging.onRegistered.map((fid) => _fid = fid);
}

/// `main()` içinde [PushService.create] sonucuyla override edilir.
final pushServiceProvider = Provider<PushService>((ref) => NoopPushService());
