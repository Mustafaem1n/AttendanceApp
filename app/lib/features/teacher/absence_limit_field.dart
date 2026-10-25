import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';

/// "Kaç devamsızlık hakkı var?" — opsiyonel; boş = sınır yok (FR-21, FR-80).
class AbsenceLimitField extends StatelessWidget {
  const AbsenceLimitField({super.key, required this.controller});

  final TextEditingController controller;

  /// Boşsa `null` (sınır yok).
  static int? parse(String text) => text.trim().isEmpty ? null : int.parse(text.trim());

  static String format(int? limit) => limit?.toString() ?? '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: l10n.absenceLimitField,
        hintText: l10n.absenceLimitHint,
        helperText: l10n.absenceLimitHelper,
        helperMaxLines: 2,
        prefixIcon: const Icon(Icons.event_busy_outlined),
      ),
      validator: (v) {
        if (v == null || v.trim().isEmpty) return null;
        final n = int.tryParse(v.trim());
        return n == null || n > 500 ? l10n.validationAbsenceLimit : null;
      },
    );
  }
}

/// "QR ile otomatik kayıt" ayarı (ders oluşturma/düzenleme).
class QrAutoEnrollSwitch extends StatelessWidget {
  const QrAutoEnrollSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: value,
      onChanged: onChanged,
      title: Text(l10n.qrAutoEnrollLabel),
      subtitle: Text(l10n.qrAutoEnrollHelper),
    );
  }
}
