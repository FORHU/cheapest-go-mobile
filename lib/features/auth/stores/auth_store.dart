import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cheapest_go_mobile/features/auth/api/auth_api.dart';
import 'package:cheapest_go_mobile/features/auth/api/google_identity.dart';
import 'package:cheapest_go_mobile/features/auth/contracts/auth_contract.dart';
import 'package:cheapest_go_mobile/shared/auth/permissions.dart';
import 'package:cheapest_go_mobile/shared/saved/saved_trips_store.dart';
import 'package:cheapest_go_mobile/shared/auth/rbac.dart';
import 'package:cheapest_go_mobile/shared/auth/roles.dart';
import 'package:cheapest_go_mobile/shared/errors/api_error.dart';
import 'package:cheapest_go_mobile/shared/errors/error_router.dart' as errors;
import 'package:cheapest_go_mobile/shared/lib/env.dart';
import 'package:cheapest_go_mobile/shared/lib/token.dart';

/// The default account in the mock build.
const AuthUser kDemoUser = AuthUser(
  id: 'demo-juan-dela-cruz',
  email: 'juan.delacruz@cheapestgo.dev',
  firstName: 'Juan',
  lastName: 'Dela Cruz',
  role: Role.user,
);

/// Password for [kDemoUser] in the mock build.
const String kDemoPassword = 'cheapestgo123';

class AuthStore extends ChangeNotifier {
  AuthStore({this.mock = kMockAuth, AuthApi? api}) : _given = api;

  /// Given in tests; the app's own otherwise.
  final AuthApi? _given;
  AuthApi get _api => _given ?? authApi;

  /// Keep auth on the device instead of calling the API.
  final bool mock;

  static const String _cachedUserKey = 'cheapestgo_cached_user';

  /// Set when the traveler signs out, so the demo user isn't signed back in
  /// on the next launch.
  static const String _signedOutKey = 'cheapestgo_signed_out';

  AuthUser? _user;
  bool _isLoading = false;
  String? _errorMessage;

  AuthUser? get user => _user;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _user != null;
  Role get currentRole => _user?.role ?? Role.guest;
  String? get errorMessage => _errorMessage;

  /// Clears a stale error so it doesn't carry over between auth screens.
  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> restoreSession() async {
    _isLoading = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cachedUserKey);
      if (raw != null && raw.isNotEmpty) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        _user = AuthUser.fromJson(map);
        notifyListeners();
      }
      if (mock) {
        if (_user == null && !(prefs.getBool(_signedOutKey) ?? false)) {
          await _signIn(kDemoUser);
        }
        return;
      }
      final fresh = await _api.fetchCurrentUser();
      if (fresh != null) {
        _user = fresh;
        await prefs.setString(_cachedUserKey, jsonEncode(fresh.toJson()));
      }
    } on ApiError catch (err) {
      // Being offline and being refused are not the same thing. A dropped connection leaves
      // the cached user in place, because they are still signed in and the app is still
      // theirs. A 401 means this device is holding a session the server will not accept, and
      // keeping it signs them into an app where every request fails — which, once there was a
      // gate in front of it (#62), left the app waiting on a screen it could never leave.
      if (err.category == ErrorCategory.auth) {
        _user = null;
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove(_cachedUserKey);
        } catch (_) {}
        await tokenStorage.clearTokens();
      }
    } catch (_) {
      // Anything else: keep the cached user, as before. Offline is not signed out.
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Signs in the demo account (mock build).
  Future<void> signInDemo() async {
    _errorMessage = null;
    await _signIn(kDemoUser);
    notifyListeners();
  }

  Future<void> _signIn(AuthUser u) async {
    _user = u;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cachedUserKey, jsonEncode(u.toJson()));
      await prefs.remove(_signedOutKey);
    } catch (_) {}
  }

  Future<bool> login(String email, String password, {AppLocalizations? t}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    if (mock) {
      final ok = email.trim().toLowerCase() == kDemoUser.email && password == kDemoPassword;
      if (ok) {
        await _signIn(kDemoUser);
      } else {
        _errorMessage = 'In this test build, sign in as ${kDemoUser.email} with password $kDemoPassword.';
      }
      _isLoading = false;
      notifyListeners();
      return ok;
    }
    try {
      final u = await _api.login(email: email, password: password);
      _user = u;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_cachedUserKey, jsonEncode(u.toJson()));
      } catch (_) {}
      return true;
    } catch (err) {
      _errorMessage = errors.errorMessage(err, t: t);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Sign-up, step one. api-v2 emails a code and makes no account until [confirmSignup] has it;
  /// a mock build has nobody to email and signs in at once.
  Future<bool> register(RegisterInput input, {AppLocalizations? t}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    if (mock) {
      try {
        input.validate(t: t);
        final email = input.email.trim().toLowerCase();
        await _signIn(
          AuthUser(
            id: 'local-$email',
            email: email,
            firstName: input.firstName.trim(),
            lastName: input.lastName.trim(),
            role: Role.user,
          ),
        );
        return true;
      } catch (err) {
        _errorMessage = errors.errorMessage(err, t: t);
        return false;
      } finally {
        _isLoading = false;
        notifyListeners();
      }
    }
    try {
      await _keepPending(await _api.startSignup(input, locale: t?.localeName ?? 'en'));
      return true;
    } catch (err) {
      _errorMessage = errors.errorMessage(err, t: t);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// The sign-up waiting for its code. Kept on the device: reading the code means leaving for the
  /// mail app, and Android may close this one meanwhile.
  static const String _pendingSignupKey = 'cheapestgo_pending_signup';
  PendingSignup? _pendingSignup;
  PendingSignup? get pendingSignup => _pendingSignup;

  Future<void> _keepPending(PendingSignup? pending) async {
    _pendingSignup = pending;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (pending == null) {
        await prefs.remove(_pendingSignupKey);
      } else {
        await prefs.setString(_pendingSignupKey, jsonEncode(pending.toJson()));
      }
    } catch (_) {}
  }

  /// Picks up a sign-up left waiting for its code, if there is one from the last day.
  Future<void> restorePendingSignup() async {
    if (_pendingSignup != null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_pendingSignupKey);
      final kept = raw == null ? null : PendingSignup.tryParse(jsonDecode(raw));
      if (kept == null || kept.isStale) return;
      _pendingSignup = kept;
      notifyListeners();
    } catch (_) {}
  }

  /// Starts again with another email.
  Future<void> cancelSignup() async {
    await _keepPending(null);
    _errorMessage = null;
    notifyListeners();
  }

  /// Throws what the API refused with: the code's own field says why.
  Future<void> resendSignup() async {
    final pending = _pendingSignup!;
    await _api.resendSignup(pending.token);
    await _keepPending(pending.sentAgain());
    notifyListeners();
  }

  /// The code is right: the account exists and is signed in. Throws what the API refused with.
  Future<void> confirmSignup(String code) async {
    final user = await _api.confirmSignup(_pendingSignup!, code);
    await _signIn(user);
    await _keepPending(null);
    notifyListeners();
  }

  Future<bool> resetPassword(String email, {AppLocalizations? t}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    if (mock) {
      // Nothing to send in the test build; behave as if the email went out.
      _isLoading = false;
      notifyListeners();
      return true;
    }
    try {
      await _api.resetPassword(email);
      return true;
    } catch (err) {
      _errorMessage = errors.errorMessage(err, t: t);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Sets a new password from an emailed token. See #45.
  Future<bool> confirmPasswordReset(String token, String password, {AppLocalizations? t}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    if (mock) {
      _isLoading = false;
      notifyListeners();
      return true;
    }
    try {
      await _api.confirmPasswordReset(token, password);
      return true;
    } catch (err) {
      _errorMessage = errors.errorMessage(err, t: t);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Signs in with Google. See #45.
  ///
  /// Returns false when the traveller backed out of the account picker — their decision, so
  /// no error is set and nothing is said. A genuine failure sets [errorMessage] as the
  /// password path does.
  ///
  /// Available in a mock build too: unlike a password, there is no fake Google to stand in
  /// for, so this always goes to api-v2. A build without a client id has no button at all.
  Future<bool> signInWithGoogle({AppLocalizations? t}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final idToken = await googleIdentity.idToken();
      if (idToken == null || idToken.isEmpty) return false;

      final user = await _api.signInWithGoogle(idToken);
      _user = user;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_cachedUserKey, jsonEncode(user.toJson()));
        await prefs.remove(_signedOutKey);
      } catch (_) {}
      return true;
    } on GoogleNotConfigured {
      // The build has no client id, which is a deployment fact and not something the person
      // holding the phone can do anything about — so they get the app's general sentence, in
      // their own language, rather than a note about configuration in English.
      _errorMessage = t?.errors_generic ?? 'Something went wrong. Please try again.';
      return false;
    } catch (err) {
      _errorMessage = errors.errorMessage(err, t: t);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    _isLoading = true;
    notifyListeners();
    try {
      if (!mock) await _api.logout();
      // Also let go of the Google account, or the next sign-in silently picks the same one
      // with no chance to choose another.
      await googleIdentity.forget();
      // And the shortlist, which belongs to the account that is leaving. Holding it would
      // show one person's saved stays to whoever signs in next on this phone.
      savedTripsStore.forget();
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_cachedUserKey);
      if (mock) await prefs.setBool(_signedOutKey, true);
    } catch (_) {}
    _user = null;
    _isLoading = false;
    notifyListeners();
  }

  bool can(Permission permission, {PermissionContext context = const PermissionContext()}) {
    return hasPermission(currentRole, permission, context: context, userId: _user?.id);
  }
}

final AuthStore authStore = AuthStore();
