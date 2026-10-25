import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/error_messages.dart';
import '../features/auth/auth_controller.dart';
import '../features/courses/terms_repository.dart';
import '../features/notifications/notifications_screen.dart';
import '../l10n/app_localizations.dart';
import 'async_view.dart';

/// Rol ana sayfalarının ortak iskeleti: selamlama + aktif dönem, ana buton,
/// kısayollar ve program alanı.
class HomeScaffold extends ConsumerWidget {
  const HomeScaffold({
    super.key,
    this.actions = const [],
    this.primary,
    this.body,
    this.onRefresh,
    this.showSettings = true,
  });

  final Widget? primary;
  final List<Widget> actions;

  /// Aktif dönem varsa gösterilir (ör. haftalık program).
  final Widget? body;
  final Future<void> Function()? onRefresh;

  /// Alt barlı rollerde ayarlar Profil sekmesindedir.
  final bool showSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final user = ref.watch(authControllerProvider).value;
    final term = ref.watch(activeTermProvider);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(user == null ? l10n.appTitle : l10n.homeWelcome(user.firstName)),
            Text(
              [
                if (user != null) l10n.roleName(user.role),
                term.value?.name ?? (term.hasValue ? l10n.termNone : null),
              ].nonNulls.join(' · '),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          if (user != null) const NotificationBell(),
          if (showSettings)
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: l10n.settingsTitle,
              onPressed: () => context.push('/settings'),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ?primary,
                  if (primary != null && actions.isNotEmpty) const SizedBox(height: 12),
                  if (actions.isNotEmpty) Wrap(spacing: 8, runSpacing: 8, children: actions),
                ],
              ),
            ),
            Expanded(
              child: AsyncView(
                value: term,
                onRetry: () => ref.invalidate(activeTermProvider),
                data: (t) => t == null
                    ? EmptyState(
                        icon: Icons.event_busy_outlined,
                        message: '${l10n.termNone}\n${l10n.termNoneHint}',
                      )
                    : (body ?? const SizedBox.shrink()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ana sayfa kısayolu.
class QuickAction extends StatelessWidget {
  const QuickAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Badge(isLabelVisible: badge > 0, label: Text('$badge'), child: Icon(icon, size: 20)),
      label: Text(label),
      onPressed: onTap,
    );
  }
}

/// Ana sayfadaki büyük düğme ("Yoklama Al" / "Yoklamaya Katıl").
class PrimaryHomeButton extends StatelessWidget {
  const PrimaryHomeButton({
    super.key,
    required this.icon,
    required this.label,
    this.onPressed,
    this.caption,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  /// Düğme pasifken altında gösterilen açıklama.
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 28),
          label: Text(label, style: const TextStyle(fontSize: 18)),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
        ),
        if (caption != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              caption!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}
