import '../api/api_exceptions.dart';
import 'app_localizations.dart';

/// Known backend codes → translated text; unknown server messages fall through raw (same rule as the web apps).
String errorMessage(AppLocalizations l10n, Object error) => switch (error) {
      NetworkException() => l10n.errorsNetwork,
      ServerUnavailableException() => l10n.errorsServerWaking,
      UnauthorizedException(:final code) => _byCode(l10n, code) ?? l10n.errorsSessionExpired,
      ApiProblemException(:final code, :final detail, :final validationErrors) => _byCode(l10n, code) ??
          (validationErrors.isNotEmpty ? validationErrors.values.first.first : null) ??
          detail ??
          l10n.errorsUnknown,
      _ => l10n.errorsUnknown,
    };

String? _byCode(AppLocalizations l10n, String? code) => switch (code) {
      'Recipe.NotFound' => l10n.errorsRecipeNotFound,
      'AuthRequired' => l10n.errorsAuthRequired,
      'InvalidCredentials' => l10n.errorsInvalidCredentials,
      'EmailExists' => l10n.errorsEmailExists,
      'AuthProviderMismatch' => l10n.errorsAuthProviderMismatch,
      'SessionExpired' => l10n.errorsSessionExpired,
      'NotAMember' => l10n.errorsNotAMember,
      _ => null,
    };
