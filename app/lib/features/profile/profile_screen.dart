import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../core/reminders.dart';
import '../../core/validators.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/appearance_settings.dart';
import '../../shared/async_view.dart';
import '../../shared/password_field.dart';
import '../auth/auth_controller.dart';
import '../auth/user.dart';
import '../device_request/models.dart';
import '../student/student_repository.dart';
import '../teacher/device_requests_repository.dart';
import 'profile_repository.dart';

/// Profil sekmesi: hesap bilgileri, e-posta/şifre, cihaz talebi (öğrenci) veya
/// Talepler (öğretmen), görünüm ve çıkış.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final user = ref.watch(authControllerProvider).value;
    if (user == null) return const Scaffold();
    final isStudent = user.role == UserRole.student;
    final base = isStudent ? '/student/profile' : '/teacher/profile';

    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navProfile)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          ListTile(
            contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            leading: CircleAvatar(radius: 28, child: Text(user.firstName.characters.first)),
            title: Text(user.fullName, style: theme.textTheme.titleLarge),
            subtitle: Text(
              [l10n.roleName(user.role), user.studentNo, user.email].nonNulls.join(' · '),
            ),
          ),
          section(l10n.accountSection),
          ListTile(
            leading: const Icon(Icons.alternate_email),
            title: Text(l10n.changeEmail),
            subtitle: Text(user.email),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showDialog<void>(context: context, builder: (_) => const _EmailDialog()),
          ),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: Text(l10n.changePassword),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                showDialog<void>(context: context, builder: (_) => const _PasswordDialog()),
          ),
          if (isStudent)
            const _TransferTile()
          else
            ListTile(
              leading: Badge(
                isLabelVisible: (ref.watch(pendingDeviceRequestCountProvider).value ?? 0) > 0,
                label: Text('${ref.watch(pendingDeviceRequestCountProvider).value ?? 0}'),
                child: const Icon(Icons.phonelink_setup_outlined),
              ),
              title: Text(l10n.requestsTitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await context.push('$base/requests');
                ref.invalidate(pendingDeviceRequestCountProvider);
              },
            ),
          if (isStudent) ...[section(l10n.notificationsSection), const _RemindersTile()],
          section(l10n.appearanceSection),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: AppearanceSettings()),
          const SizedBox(height: 32),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: OutlinedButton.icon(
              onPressed: () async {
                if (await confirmLogout(context)) {
                  await ref.read(authControllerProvider.notifier).logout();
                }
              },
              icon: const Icon(Icons.logout),
              label: Text(l10n.logoutAction),
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TransferTile extends ConsumerWidget {
  const _TransferTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final req = ref.watch(myTransferProvider).value;
    final status = switch (req) {
      null => null,
      MyDeviceRequest(status: DeviceRequestStatus.pending) => l10n.transferPending,
      MyDeviceRequest(usedAt: _?) => l10n.transferUsed,
      MyDeviceRequest(status: DeviceRequestStatus.approved) => l10n.transferApproved,
      MyDeviceRequest(status: DeviceRequestStatus.rejected) => l10n.transferRejected,
    };
    return ListTile(
      leading: const Icon(Icons.phonelink_setup_outlined),
      title: Text(l10n.deviceTransferTitle),
      subtitle: status == null ? null : Text(status),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        await context.push('/student/profile/device-transfer');
        ref.invalidate(myTransferProvider); // öğretmen bu arada karar vermiş olabilir
      },
    );
  }
}

class _EmailDialog extends ConsumerStatefulWidget {
  const _EmailDialog();

  @override
  ConsumerState<_EmailDialog> createState() => _EmailDialogState();
}

class _EmailDialogState extends ConsumerState<_EmailDialog> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final user = await ref
          .read(profileRepositoryProvider)
          .changeEmail(_password.text, _email.text.trim());
      await ref.read(authControllerProvider.notifier).updateUser(user);
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, l10n.emailChanged);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = l10n.apiError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.changeEmail),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null)
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            TextFormField(
              controller: _email,
              decoration: InputDecoration(labelText: l10n.newEmailLabel),
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              validator: Validators.email(l10n),
            ),
            const SizedBox(height: 12),
            PasswordField(
              controller: _password,
              label: l10n.currentPasswordLabel,
              validator: Validators.required(l10n),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(onPressed: _saving ? null : _save, child: Text(l10n.save)),
      ],
    );
  }
}

class _PasswordDialog extends ConsumerStatefulWidget {
  const _PasswordDialog();

  @override
  ConsumerState<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends ConsumerState<_PasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_current, _next, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(profileRepositoryProvider).changePassword(_current.text, _next.text);
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, l10n.passwordChanged);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = l10n.apiError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.changePassword),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error != null)
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              PasswordField(
                controller: _current,
                label: l10n.currentPasswordLabel,
                validator: Validators.required(l10n),
              ),
              const SizedBox(height: 12),
              PasswordField(
                controller: _next,
                label: l10n.newPasswordLabel,
                autofillHints: const [AutofillHints.newPassword],
                validator: Validators.password(l10n),
              ),
              const SizedBox(height: 12),
              PasswordField(
                controller: _confirm,
                label: l10n.passwordConfirmLabel,
                autofillHints: const [AutofillHints.newPassword],
                validator: Validators.matches(l10n, () => _next.text),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(onPressed: _saving ? null : _save, child: Text(l10n.save)),
      ],
    );
  }
}

/// Ders hatırlatıcısı: açılınca bildirim izni istenir, ders programından hatırlatıcılar kurulur.
class _RemindersTile extends ConsumerStatefulWidget {
  const _RemindersTile();

  @override
  ConsumerState<_RemindersTile> createState() => _RemindersTileState();
}

class _RemindersTileState extends ConsumerState<_RemindersTile> {
  bool _busy = false;

  Future<void> _toggle(bool on) async {
    final l10n = AppLocalizations.of(context);
    final service = ref.read(reminderServiceProvider);
    setState(() => _busy = true);
    try {
      if (on && !await service.requestPermission()) {
        if (mounted) showSnack(context, l10n.remindersDenied);
        return;
      }
      await ref.read(remindersEnabledProvider.notifier).set(on);
      final entries = on ? await ref.read(myScheduleProvider.future) : null;
      if (mounted) await syncReminders(ref, entries, context);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, l10n.apiError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SwitchListTile(
      secondary: const Icon(Icons.alarm_outlined),
      title: Text(l10n.remindersTitle),
      subtitle: Text(l10n.remindersSubtitle),
      value: ref.watch(remindersEnabledProvider),
      onChanged: _busy ? null : _toggle,
    );
  }
}
