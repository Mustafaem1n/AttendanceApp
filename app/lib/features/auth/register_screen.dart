import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../core/validators.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/error_banner.dart';
import '../../shared/password_field.dart';
import 'auth_controller.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _studentNo = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordConfirm = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _studentNo, _email, _password, _passwordConfirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authControllerProvider.notifier)
          .register(
            firstName: _firstName.text,
            lastName: _lastName.text,
            studentNo: _studentNo.text,
            email: _email.text,
            password: _password.text,
          );
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'DEVICE_MISMATCH' || e.code == 'DEVICE_REQUEST_PENDING') {
        context.go('/device-request', extra: e.details['device_request_token']);
        return;
      }
      setState(() => _error = AppLocalizations.of(context).apiError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    const gap = SizedBox(height: 16);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.registerTitle)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card.filled(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              const Icon(Icons.phone_android),
                              const SizedBox(width: 12),
                              Expanded(child: Text(l10n.registerInfo)),
                            ],
                          ),
                        ),
                      ),
                      gap,
                      if (_error != null) ...[ErrorBanner(_error!), gap],
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _firstName,
                              decoration: InputDecoration(labelText: l10n.firstNameLabel),
                              autofillHints: const [AutofillHints.givenName],
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              validator: Validators.required(l10n),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _lastName,
                              decoration: InputDecoration(labelText: l10n.lastNameLabel),
                              autofillHints: const [AutofillHints.familyName],
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              validator: Validators.required(l10n),
                            ),
                          ),
                        ],
                      ),
                      gap,
                      TextFormField(
                        controller: _studentNo,
                        decoration: InputDecoration(
                          labelText: l10n.studentNoLabel,
                          prefixIcon: const Icon(Icons.badge_outlined),
                        ),
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        validator: Validators.studentNo(l10n),
                      ),
                      gap,
                      TextFormField(
                        controller: _email,
                        decoration: InputDecoration(
                          labelText: l10n.emailLabel,
                          prefixIcon: const Icon(Icons.alternate_email),
                        ),
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        validator: Validators.email(l10n),
                      ),
                      gap,
                      PasswordField(
                        controller: _password,
                        label: l10n.passwordLabel,
                        autofillHints: const [AutofillHints.newPassword],
                        textInputAction: TextInputAction.next,
                        validator: Validators.password(l10n),
                      ),
                      gap,
                      PasswordField(
                        controller: _passwordConfirm,
                        label: l10n.passwordConfirmLabel,
                        autofillHints: const [AutofillHints.newPassword],
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(),
                        validator: Validators.matches(l10n, () => _password.text),
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _loading ? null : _submit,
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        child: _loading
                            ? const SizedBox.square(
                                dimension: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5),
                              )
                            : Text(l10n.registerAction),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(l10n.haveAccount),
                          TextButton(
                            onPressed: _loading ? null : () => context.go('/login'),
                            child: Text(l10n.loginTitle),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
