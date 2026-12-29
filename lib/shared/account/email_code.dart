import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/errors/api_error.dart';

/// The emailed six-digit code that proves a person reads mail at an address: V2's
/// `email-code.ts`, against api-v2's `emailConfirmation.service`. Sign-up uses it before an
/// account exists; a signed-in account uses it to confirm the address it already has.

/// How long the API makes a person wait between two codes.
const resendWait = Duration(seconds: 60);

/// A refusal from the code endpoints, in the reader's own language.
String codeErrorMessage(AppLocalizations t, Object error) {
  if (error is! ApiError) return t.auth_code_errorGeneral;
  if (error.category == ErrorCategory.network) return t.mobile_errors_network;
  switch (error.code) {
    case 'CODE_INVALID':
      final left = error.body?['attemptsLeft'];
      return left is num && left > 0
          // gen-l10n leaves the plural's `#` in; see `withCount`.
          ? t.auth_code_errorInvalid(left).replaceAll('#', '$left')
          : t.auth_code_errorLocked;
    case 'CODE_EXPIRED':
      return t.auth_code_errorExpired;
    case 'CODE_LOCKED':
      return t.auth_code_errorLocked;
    case 'SIGNUP_EXPIRED':
      return t.auth_code_errorSignupExpired;
    case 'RESEND_TOO_SOON':
      return t.auth_code_errorTooSoon;
    case 'RATE_LIMITED':
      return t.auth_code_errorTooMany;
    case 'EMAIL_UNAVAILABLE':
      return t.auth_code_errorUnavailable;
    case 'EMAIL_TAKEN':
      return t.auth_code_errorTaken;
    case 'VALIDATION_ERROR':
      return t.auth_code_errorFormat;
    default:
      return t.auth_code_errorGeneral;
  }
}
