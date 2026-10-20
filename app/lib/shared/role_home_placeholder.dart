import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/error_messages.dart';
import '../features/auth/auth_controller.dart';
import '../l10n/app_localizations.dart';

/// Rol ana sayfaları sonraki fazlarda dolacak; şimdilik karşılama + ayarlar.
class RoleHomePlaceholder extends ConsumerWidget {
  const RoleHomePlaceholder({super.key, required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final user = ref.watch(authControllerProvider).value;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: l10n.settingsTitle,
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 72, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            if (user != null) ...[
              Text(l10n.homeWelcome(user.firstName), style: theme.textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(l10n.roleName(user.role), style: theme.textTheme.bodyLarge),
            ],
            const SizedBox(height: 24),
            Text(l10n.comingSoon, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
