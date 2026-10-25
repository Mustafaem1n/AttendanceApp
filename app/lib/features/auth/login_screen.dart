import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../core/validators.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/error_banner.dart';
import '../../shared/password_field.dart';
import '../device_request/device_request_repository.dart';
import 'auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  String? _error;
  bool _hasPendingRequest = false;
  final _submitKey = GlobalKey();
  double _lastInset = 0;

  @override
  void initState() {
    super.initState();
    // Uygulama yeniden açıldığında bekleyen cihaz talebine dönüş yolu.
    ref.read(deviceRequestRepositoryProvider).savedToken.then((token) {
      if (mounted && token != null) setState(() => _hasPendingRequest = true);
    });
  }

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).login(_identifier.text, _password.text);
      // Yönlendirmeyi router yapar.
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
    final theme = Theme.of(context);
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final keyboardOpen = inset > 0;
    if (inset > _lastInset) {
      // Klavye açılırken giriş butonu klavyenin altında kalmasın.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _submitKey.currentContext;
        if (target != null && target.mounted) {
          Scrollable.ensureVisible(
            target,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          );
        }
      });
    }
    _lastInset = inset;
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: l10n.settingsTitle,
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AnimatedSize(
                        duration: const Duration(milliseconds: 200),
                        child: Icon(
                          Icons.qr_code_2_rounded,
                          size: keyboardOpen ? 48 : 88,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l10n.appTitle,
                        style: theme.textTheme.headlineMedium,
                        textAlign: TextAlign.center,
                      ),
                      Text(
                        l10n.loginSubtitle,
                        style: theme.textTheme.bodyLarge,
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: keyboardOpen ? 16 : 32),
                      if (_hasPendingRequest) ...[
                        Card.filled(
                          child: ListTile(
                            leading: const Icon(Icons.hourglass_top_rounded),
                            title: Text(l10n.deviceRequestPendingBanner),
                            trailing: TextButton(
                              onPressed: () => context.go('/device-request'),
                              child: Text(l10n.deviceRequestViewStatus),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 16)],
                      TextFormField(
                        controller: _identifier,
                        decoration: InputDecoration(
                          labelText: l10n.identifierLabel,
                          prefixIcon: const Icon(Icons.person_outline),
                        ),
                        autofillHints: const [AutofillHints.username, AutofillHints.email],
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        validator: Validators.required(l10n),
                      ),
                      const SizedBox(height: 16),
                      PasswordField(
                        controller: _password,
                        label: l10n.passwordLabel,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(),
                        validator: Validators.required(l10n),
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
                            : Text(l10n.loginTitle),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        // Klavye açılınca buraya kadar kaydırılır: buton ve altındaki bağlantı görünür.
                        key: _submitKey,
                        child: TextButton(
                          onPressed: () => showDialog<void>(
                            context: context,
                            builder: (context) => AlertDialog(
                              icon: const Icon(Icons.lock_reset_rounded),
                              title: Text(l10n.forgotPasswordTitle),
                              content: Text(l10n.forgotPasswordBody),
                              actions: [
                                FilledButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: Text(l10n.done),
                                ),
                              ],
                            ),
                          ),
                          child: Text(l10n.forgotPassword),
                        ),
                      ),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(l10n.noAccount),
                          TextButton(
                            onPressed: _loading ? null : () => context.push('/register'),
                            child: Text(l10n.registerAction),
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
