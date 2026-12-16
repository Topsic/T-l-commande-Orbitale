import '../l10n/gen/app_localizations.dart';

/// Message affiché pour un code d'erreur de connexion.
String connectionErrorText(AppLocalizations l10n, String code) =>
    switch (code) {
      'bad_token' || 'expired' => l10n.errorBadToken,
      'unreachable' => l10n.errorUnreachable,
      'revoked' => l10n.errorRevoked,
      'rate_limited' => l10n.errorRateLimited,
      'proto_mismatch' => l10n.errorProtoMismatch,
      _ => l10n.errorGeneric(code),
    };
