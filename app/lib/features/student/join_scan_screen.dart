import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../attendance/scanner_view.dart';
import '../courses/join_code.dart';

/// Derse katılım QR'ını okutur; geçerli kodu çağırana döndürür (`context.pop(code)`).
class JoinScanScreen extends ConsumerStatefulWidget {
  const JoinScanScreen({super.key});

  @override
  ConsumerState<JoinScanScreen> createState() => _JoinScanScreenState();
}

class _JoinScanScreenState extends ConsumerState<JoinScanScreen> {
  bool _done = false;
  String? _error;

  void _onCode(String raw) {
    if (_done) return;
    final code = JoinCode.parse(raw);
    if (code == null) {
      setState(() => _error = AppLocalizations.of(context).joinQrInvalid);
      return;
    }
    _done = true;
    context.pop(code);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(l10n.scanJoinTitle),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          ref.watch(scannerViewProvider)(_onCode),
          if (_error != null)
            Positioned(
              left: 24,
              right: 24,
              bottom: 120,
              child: Material(
                color: Theme.of(context).colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
