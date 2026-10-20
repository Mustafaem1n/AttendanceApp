import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';

/// Talep formu Faz 2'de eklenecek; [deviceRequestToken] o ekrana aktarılacak.
class DeviceMismatchScreen extends StatelessWidget {
  const DeviceMismatchScreen({super.key, this.deviceRequestToken});

  final String? deviceRequestToken;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.phonelink_lock_rounded, size: 88, color: theme.colorScheme.error),
                  const SizedBox(height: 16),
                  Text(
                    l10n.deviceMismatchTitle,
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(l10n.deviceMismatchBody, textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  Text(
                    l10n.deviceMismatchReinstallHint,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 32),
                  FilledButton.icon(
                    onPressed: null,
                    icon: const Icon(Icons.send_outlined),
                    label: Text('${l10n.deviceRequestAction} · ${l10n.comingSoon}'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  ),
                  const SizedBox(height: 8),
                  TextButton(onPressed: () => context.go('/login'), child: Text(l10n.backToLogin)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
