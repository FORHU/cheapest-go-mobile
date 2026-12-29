import 'package:cheapest_go_mobile/shared/lib/http.dart';

/// What the account page asks about the signed-in account, and the two things it can do to it:
/// confirm its address, and delete it. api-v2's `/users/details`, `/auth/email/confirm` and
/// `/users/me`.
class AccountDetailsApi {
  AccountDetailsApi({HttpClientAdapter? client}) : _client = client ?? http;

  final HttpClientAdapter _client;

  static const _signedIn = HttpRequestOptions(useMobileApiKey: true, requiresAuth: true);

  /// Null for either answer the API does not give, as an older one would not.
  Future<({bool? hasPassword, bool? emailVerified})> get() async {
    final res = await _client.get('/api/v2/users/details', options: _signedIn);
    final details = res is Map<String, dynamic> ? res['details'] : null;
    final d = details is Map ? details : const {};
    return (hasPassword: d['hasPassword'] as bool?, emailVerified: d['emailVerified'] as bool?);
  }

  /// Emails a code to the account's own address. True when there was nothing left to confirm.
  Future<bool> startEmailConfirmation(String locale) async {
    final res = await _client.post('/api/v2/auth/email/confirm/start', body: {'locale': locale}, options: _signedIn);
    return res is Map && res['alreadyConfirmed'] == true;
  }

  Future<void> confirmEmail(String code) =>
      _client.post('/api/v2/auth/email/confirm', body: {'code': code}, options: _signedIn);

  /// Deletes the account for good. [password] when it has one; the API refuses without it.
  Future<void> deleteAccount({String? password}) => _client.delete(
    '/api/v2/users/me',
    body: {'confirm': true, 'password': ?password},
    options: _signedIn,
  );
}

/// Replaced in tests.
AccountDetailsApi accountDetailsApi = AccountDetailsApi();
