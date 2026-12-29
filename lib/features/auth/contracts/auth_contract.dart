import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/auth/roles.dart';
import 'package:cheapest_go_mobile/shared/errors/api_error.dart';

class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.role,
    this.avatar,
  });

  final String id;
  final String email;
  final String firstName;
  final String lastName;
  final Role role;
  final String? avatar;

  String get fullName => '$firstName $lastName'.trim();

  factory AuthUser.fromJson(
    Map<String, dynamic> json, {
    String? fallbackEmail,
    String? fallbackFirstName,
    String? fallbackLastName,
  }) {
    final id = (json['id'] ?? '').toString();
    if (id.isEmpty) {
      throw ApiError(
        'Invalid user contract: missing id',
        category: ErrorCategory.validation,
      );
    }
    return AuthUser(
      id: id,
      email: (json['email'] ?? fallbackEmail ?? '').toString(),
      firstName:
          (json['firstName'] ?? json['first_name'] ?? fallbackFirstName ?? '')
              .toString(),
      lastName:
          (json['lastName'] ?? json['last_name'] ?? fallbackLastName ?? '')
              .toString(),
      avatar: (json['avatarUrl'] ?? json['avatar_url'] ?? json['avatar'])
          ?.toString(),
      role: Role.fromString(json['role']?.toString()),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'firstName': firstName,
        'lastName': lastName,
        'avatar': avatar,
        'role': role.name,
      };
}

/// A sign-up waiting for the code from the person's email.
class PendingSignup {
  const PendingSignup({required this.token, required this.email, required this.sentAt});

  final String token;
  final String email;

  /// When the last code went, which the wait before another is counted from.
  final DateTime sentAt;

  /// api-v2 keeps an unfinished sign-up for a day.
  bool get isStale => DateTime.now().difference(sentAt) > const Duration(hours: 24);

  PendingSignup sentAgain() => PendingSignup(token: token, email: email, sentAt: DateTime.now());

  Map<String, dynamic> toJson() => {'token': token, 'email': email, 'sentAt': sentAt.millisecondsSinceEpoch};

  static PendingSignup? tryParse(Object? json) {
    if (json is! Map || json['token'] is! String || json['email'] is! String || json['sentAt'] is! int) return null;
    return PendingSignup(
      token: json['token'] as String,
      email: json['email'] as String,
      sentAt: DateTime.fromMillisecondsSinceEpoch(json['sentAt'] as int),
    );
  }
}

class RegisterInput {
  const RegisterInput({
    required this.email,
    required this.password,
    required this.firstName,
    required this.lastName,
  });

  final String email;
  final String password;
  final String firstName;
  final String lastName;

  /// A last check before the account is asked for, matching V2's rules. See #45.
  ///
  /// The form has already said all of this in V2's own words — `auth_form_widgets.dart`
  /// validates every field against the mirrored copy, and nothing reaches here until it
  /// passes. This is the guard for a caller that did not go through the form, so its
  /// wording is a backstop and not what a traveller normally reads.
  ///
  /// **A last name is not required**, because V2 does not require one: its register form
  /// checks `firstName` alone, which is why no "last name is required" message exists to
  /// mirror. Demanding one here turned somebody away that the web would have let in.
  /// [t] comes from the screen, because a contract has no context of its own. Without it the
  /// English stands, which is what a caller outside a widget tree gets.
  ///
  /// These three reach a traveller: the form's own validators catch most of it, but anything
  /// that gets past them surfaces as this message on the sign-up screen — in English, on a
  /// Korean screen, which is what #75 photographed.
  void validate({AppLocalizations? t}) {
    if (!email.contains('@')) {
      throw ApiError(t?.auth_emailInvalid ?? 'Enter a valid email',
          category: ErrorCategory.validation);
    }
    if (password.length < 8) {
      throw ApiError(t?.auth_atLeast8 ?? 'Password must be at least 8 characters',
          category: ErrorCategory.validation);
    }
    if (firstName.trim().isEmpty) {
      throw ApiError(t?.auth_firstNameRequired ?? 'First name is required',
          category: ErrorCategory.validation);
    }
  }

  // Matches `registerSchema` in `cheapestgo-api-v2/src/controllers/auth.controller.ts`
  Map<String, dynamic> toJson() => {
        'email': email.trim(),
        'password': password,
        'first_name': firstName.trim(),
        'last_name': lastName.trim(),
      };
}
