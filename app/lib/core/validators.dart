import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';

typedef Validator = String? Function(String?);

/// Form doğrulamaları; kurallar backend şemalarıyla (schemas/auth.py) aynıdır.
abstract final class Validators {
  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _studentNo = RegExp(r'^\w{3,32}$');
  static final _courseCode = RegExp(r'^[A-Z0-9-]{2,16}$');

  static Validator required(AppLocalizations l10n) =>
      (v) => (v == null || v.trim().isEmpty) ? l10n.validationRequired : null;

  static Validator email(AppLocalizations l10n) => (v) {
    if (v == null || v.trim().isEmpty) return l10n.validationRequired;
    return _email.hasMatch(v.trim()) ? null : l10n.validationEmail;
  };

  static Validator studentNo(AppLocalizations l10n) => (v) {
    if (v == null || v.trim().isEmpty) return l10n.validationRequired;
    return _studentNo.hasMatch(v.trim()) ? null : l10n.validationStudentNo;
  };

  static Validator courseCode(AppLocalizations l10n) => (v) {
    if (v == null || v.isEmpty) return l10n.validationRequired;
    return _courseCode.hasMatch(v) ? null : l10n.validationCourseCode;
  };

  static Validator password(AppLocalizations l10n) => (v) {
    if (v == null || v.isEmpty) return l10n.validationRequired;
    return v.length < 8 ? l10n.validationPasswordLength : null;
  };

  static Validator matches(AppLocalizations l10n, String Function() other) =>
      (v) => v == other() ? null : l10n.validationPasswordMatch;
}

/// "mat 101" → "MAT101" (sunucudaki normalleştirmeyle aynı).
class CourseCodeFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = newValue.text.replaceAll(RegExp(r'\s'), '').toUpperCase();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
