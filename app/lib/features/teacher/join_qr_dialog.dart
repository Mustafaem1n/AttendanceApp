import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../shared/schedule/format.dart';
import '../attendance/qr_screen.dart';
import '../courses/join_code.dart';

/// Derse katılım QR'ı: ilk derste tahtaya yansıtılır, öğrenciler okutup bu şubeye katılır.
class JoinQrDialog extends StatelessWidget {
  const JoinQrDialog({
    super.key,
    required this.sectionId,
    required this.courseCode,
    this.sectionName,
  });

  final int sectionId;
  final String courseCode;
  final String? sectionName;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final side = (MediaQuery.sizeOf(context).shortestSide * 0.6).clamp(200.0, 420.0);
    return AlertDialog(
      title: Text(l10n.joinQrTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: side,
              child: QrPayloadView(payload: JoinCode.build(sectionId, courseCode)),
            ),
            const SizedBox(height: 16),
            Text(
              '$courseCode · ${sectionLabel(l10n, sectionName)}',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: side,
              child: Text(
                l10n.joinQrHint,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
      actions: [FilledButton(onPressed: () => Navigator.pop(context), child: Text(l10n.done))],
    );
  }
}
