import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../shared/appearance_settings.dart';

/// Giriş yapmadan önce tema/dil ayarı. Girişten sonra bu ayarlar Profil sekmesindedir.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(padding: const EdgeInsets.all(16), children: const [AppearanceSettings()]),
    );
  }
}
