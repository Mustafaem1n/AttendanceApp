import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/preferences.dart';
import 'core/push/notification_routes.dart';
import 'core/push/push_repository.dart';
import 'core/push/push_service.dart';
import 'core/reminders.dart';
import 'core/router.dart';
import 'core/shortcuts.dart';
import 'core/theme.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/user.dart';
import 'l10n/app_localizations.dart';

class YoklamaApp extends ConsumerStatefulWidget {
  const YoklamaApp({super.key});

  @override
  ConsumerState<YoklamaApp> createState() => _YoklamaAppState();
}

class _YoklamaAppState extends ConsumerState<YoklamaApp> {
  StreamSubscription<String>? _tokenRefresh;

  /// Oturum henüz yüklenmeden açılan bildirim/kısayol hedefi.
  String? _pending;

  @override
  void initState() {
    super.initState();
    unawaited(_initNotifications());
    unawaited(ref.read(shortcutServiceProvider).init(_onShortcut));
  }

  /// Push ve ders hatırlatıcıları aynı yerel bildirim eklentisini aynı işleyiciyle başlatır.
  Future<void> _initNotifications() async {
    await ref.read(pushServiceProvider).init(_onNotificationOpened);
    await ref.read(reminderServiceProvider).init(_onNotificationOpened);
  }

  @override
  void dispose() {
    unawaited(_tokenRefresh?.cancel());
    super.dispose();
  }

  AppLocalizations get _l10n => lookupAppLocalizations(
    ref.read(localeProvider) ?? _supported(PlatformDispatcher.instance.locale),
  );

  static Locale _supported(Locale l) =>
      l.languageCode == 'en' ? const Locale('en') : const Locale('tr');

  void _onNotificationOpened(Map<String, dynamic> data) {
    final auth = ref.read(authControllerProvider);
    final path = pathForNotification(data, auth.value);
    if (path == null) return;
    _go(path, auth);
  }

  void _onShortcut(String type) {
    if (type == ShortcutService.scan) _go('/student/scan', ref.read(authControllerProvider));
  }

  void _go(String path, AsyncValue<AppUser?> auth) {
    if (auth.isLoading && !auth.hasValue) {
      _pending = path; // oturum yüklenince gidilir
      return;
    }
    // Giriş yapılmamışsa yönlendirme kuralları girişe gönderir
    ref.read(routerProvider).push(path);
  }

  /// Giriş/çıkışta: bildirim kaydı ve ana ekran kısayolu.
  Future<void> _onAuthChanged(AppUser? user) async {
    final shortcuts = ref.read(shortcutServiceProvider);
    // Önceki oturumun kimlik yenileme dinleyicisi; iptalin bitmesini beklemeye gerek yok
    unawaited(_tokenRefresh?.cancel());
    _tokenRefresh = null;
    if (user == null) {
      await shortcuts.clear();
      // Bu telefonda başka biri giriş yaparsa önceki öğrencinin hatırlatıcıları çalmasın
      await ref.read(reminderServiceProvider).cancelAll();
      return;
    }
    if (user.role == UserRole.student) {
      await shortcuts.showScan(_l10n.joinAttendance);
    } else {
      await shortcuts.clear();
    }
    final push = ref.read(pushServiceProvider);
    final repo = ref.read(pushRepositoryProvider);
    Future<void> register(String token) async {
      try {
        await repo.register(token, _l10n.localeName);
      } on Object {
        // Bildirim kaydı başarısızsa uygulama yine çalışır; sonraki açılışta tekrar denenir.
      }
    }

    final token = await push.enable();
    if (token != null) await register(token);
    _tokenRefresh = push.tokenRefresh.listen(register);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authControllerProvider, (previous, next) {
      final before = previous?.value, after = next.value;
      if (next.isLoading || before?.id == after?.id) return;
      unawaited(_onAuthChanged(after));
      final pending = _pending;
      if (pending != null && after != null) {
        _pending = null;
        ref.read(routerProvider).push(pending);
      }
    });
    // Uygulama dili değişince bildirimler de yeni dilde gelsin
    ref.listen(localeProvider, (_, _) async {
      if (ref.read(authControllerProvider).value == null) return;
      final token = await ref.read(pushServiceProvider).currentToken();
      if (token == null) return;
      try {
        await ref.read(pushRepositoryProvider).register(token, _l10n.localeName);
      } on Object {
        // sonraki açılışta yeniden kaydedilir
      }
    });
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      locale: ref.watch(localeProvider),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
