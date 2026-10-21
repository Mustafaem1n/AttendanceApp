import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/preferences.dart';
import '../l10n/app_localizations.dart';

/// Tema ve dil seçimi (FR-100, FR-101). Ayarlar ve Profil ekranlarında kullanılır.
class AppearanceSettings extends ConsumerWidget {
  const AppearanceSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.themeLabel, style: textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<ThemeMode>(
          segments: [
            ButtonSegment(value: ThemeMode.system, label: Text(l10n.themeSystem)),
            ButtonSegment(value: ThemeMode.light, label: Text(l10n.themeLight)),
            ButtonSegment(value: ThemeMode.dark, label: Text(l10n.themeDark)),
          ],
          selected: {themeMode},
          onSelectionChanged: (s) => ref.read(themeModeProvider.notifier).set(s.first),
        ),
        const SizedBox(height: 16),
        Text(l10n.languageLabel, style: textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: [
            ButtonSegment(value: 'system', label: Text(l10n.themeSystem)),
            const ButtonSegment(value: 'tr', label: Text('Türkçe')),
            const ButtonSegment(value: 'en', label: Text('English')),
          ],
          selected: {locale?.languageCode ?? 'system'},
          onSelectionChanged: (s) =>
              ref.read(localeProvider.notifier).set(s.first == 'system' ? null : Locale(s.first)),
        ),
      ],
    );
  }
}

/// Çıkış onayı; çıkış cihaz bağlantısını kaldırmaz.
Future<bool> confirmLogout(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.logoutAction),
      content: Text(l10n.logoutConfirmBody),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.logoutAction)),
      ],
    ),
  );
  return ok ?? false;
}
