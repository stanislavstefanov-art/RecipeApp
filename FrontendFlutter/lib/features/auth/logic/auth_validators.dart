import '../../../core/l10n/app_localizations.dart';

final _email = RegExp(r'^[^@\s]+@[^@\s]+$');

String? validateRequired(AppLocalizations l10n, String? value) =>
    (value == null || value.trim().isEmpty) ? l10n.validationRequired : null;

/// Lenient on purpose: the seeded `demo@local` account has no TLD.
String? validateEmail(AppLocalizations l10n, String? value) =>
    validateRequired(l10n, value) ?? (_email.hasMatch(value!.trim()) ? null : l10n.validationEmail);

/// Same rules as the React/Angular register forms.
String? validateNewPassword(AppLocalizations l10n, String? value) {
  final v = value ?? '';
  if (v.length < 8) return l10n.validationMinLength(8);
  if (!RegExp(r'[a-zA-Z]').hasMatch(v)) return l10n.validationPasswordLetter;
  if (!RegExp(r'[0-9]').hasMatch(v)) return l10n.validationPasswordDigit;
  return null;
}

String? validateDisplayName(AppLocalizations l10n, String? value) =>
    validateRequired(l10n, value) ?? (value!.length > 100 ? l10n.validationMaxLength(100) : null);
