import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import 'accounts_repository.dart';

/// Onay → geçici şifre üret → bir kez göster (kopyalanabilir).
Future<void> resetPasswordFlow(
  BuildContext context,
  WidgetRef ref, {
  required int userId,
  required String name,
}) async {
  final l10n = AppLocalizations.of(context);
  final ok = await confirmDialog(
    context,
    title: l10n.resetPasswordConfirm(name),
    body: l10n.resetPasswordBody,
    confirmLabel: l10n.resetPassword,
    destructive: true,
  );
  if (!ok || !context.mounted) return;
  try {
    final password = await ref.read(accountsRepositoryProvider).resetPassword(userId);
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => TemporaryPasswordDialog(name: name, password: password),
    );
  } on ApiException catch (e) {
    if (context.mounted) showSnack(context, l10n.apiError(e));
  }
}

class TemporaryPasswordDialog extends StatelessWidget {
  const TemporaryPasswordDialog({super.key, required this.name, required this.password});

  final String name;
  final String password;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return AlertDialog(
      icon: const Icon(Icons.key_outlined),
      title: Text(l10n.tempPasswordTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: SelectableText(
              password,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontFamily: 'monospace',
                letterSpacing: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(l10n.tempPasswordInfo(name)),
        ],
      ),
      actions: [
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: password));
            if (context.mounted) showSnack(context, l10n.copied);
          },
          icon: const Icon(Icons.copy_outlined),
          label: Text(l10n.copy),
        ),
        FilledButton(onPressed: () => Navigator.pop(context), child: Text(l10n.done)),
      ],
    );
  }
}
