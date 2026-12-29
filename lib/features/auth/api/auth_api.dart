import 'package:cheapest_go_mobile/features/auth/contracts/auth_contract.dart';
import 'package:cheapest_go_mobile/shared/lib/http.dart';
import 'package:cheapest_go_mobile/shared/lib/token.dart';

class AuthApi {
  AuthApi({HttpClientAdapter? client}) : _client = client ?? http;

  final HttpClientAdapter _client;

  Future<AuthUser?> fetchCurrentUser() async {
    final data = await _client.get('/api/v2/auth/me');
    if (data is Map<String, dynamic> && data['user'] is Map<String, dynamic>) {
      return AuthUser.fromJson(data['user'] as Map<String, dynamic>);
    }
    return null;
  }

  Future<AuthUser> login({
    required String email,
    required String password,
  }) async {
    final data = await _client.post(
      '/api/v2/auth/login',
      body: {
        'email': email.trim(),
        'password': password,
      },
      options: const HttpRequestOptions(requiresAuth: false),
    );
    if (data is Map<String, dynamic>) {
      final accessToken = data['accessToken']?.toString();
      final refreshToken = data['refreshToken']?.toString();
      if (accessToken != null && accessToken.isNotEmpty) {
        await tokenStorage.setTokens(accessToken, refreshToken);
      }
      final rawUser = (data['user'] as Map<String, dynamic>?) ?? data;
      return AuthUser.fromJson(rawUser, fallbackEmail: email);
    }
    throw StateError('Unexpected login response');
  }

  /// Signs in with the ID token Google handed the app. See #45.
  ///
  /// api-v2 answers exactly as `/auth/login` does — the same cookies, the same `{user}` — so
  /// this reads the response the same way. The token is Google's, not ours, and is never
  /// stored: it is spent on this one call and the session cookie takes over.
  Future<AuthUser> signInWithGoogle(String idToken) async {
    final data = await _client.post(
      '/api/v2/auth/google/native',
      body: {'idToken': idToken},
      options: const HttpRequestOptions(requiresAuth: false),
    );
    if (data is Map<String, dynamic>) {
      final accessToken = data['accessToken']?.toString();
      if (accessToken != null && accessToken.isNotEmpty) {
        await tokenStorage.setTokens(accessToken, data['refreshToken']?.toString());
      }
      final rawUser = (data['user'] as Map<String, dynamic>?) ?? data;
      return AuthUser.fromJson(rawUser);
    }
    throw StateError('Unexpected Google sign-in response');
  }

  /// Sign-up, step one: api-v2 emails a six-digit code and makes no account yet. The token it
  /// answers with is worth nothing without the code from the person's inbox.
  Future<PendingSignup> startSignup(RegisterInput input, {required String locale}) async {
    input.validate();
    final data = await _client.post(
      '/api/v2/auth/register/start',
      // The language the code's email is written in.
      body: {...input.toJson(), 'locale': locale},
      options: const HttpRequestOptions(requiresAuth: false),
    );
    final token = data is Map ? data['pendingToken']?.toString() ?? '' : '';
    if (token.isEmpty) throw StateError('Unexpected signup response');
    return PendingSignup(
      token: token,
      email: (data as Map)['email']?.toString() ?? input.email.trim(),
      sentAt: DateTime.now(),
    );
  }

  Future<void> resendSignup(String token) async {
    await _client.post(
      '/api/v2/auth/register/resend',
      body: {'pendingToken': token},
      options: const HttpRequestOptions(requiresAuth: false),
    );
  }

  /// Sign-up, step two: the code. The account is made only now, with its address confirmed, and
  /// signed in with the same cookies `/auth/login` sets.
  Future<AuthUser> confirmSignup(PendingSignup pending, String code) async {
    final data = await _client.post(
      '/api/v2/auth/register/confirm',
      body: {'pendingToken': pending.token, 'code': code},
      options: const HttpRequestOptions(requiresAuth: false),
    );
    if (data is Map<String, dynamic>) {
      final accessToken = data['accessToken']?.toString();
      final refreshToken = data['refreshToken']?.toString();
      if (accessToken != null && accessToken.isNotEmpty) {
        await tokenStorage.setTokens(accessToken, refreshToken);
      }
      final rawUser = (data['user'] as Map<String, dynamic>?) ?? data;
      return AuthUser.fromJson(rawUser, fallbackEmail: pending.email);
    }
    throw StateError('Unexpected signup response');
  }

  Future<void> resetPassword(String email) async {
    await _client.post(
      '/api/v2/auth/request-reset',
      body: {'email': email.trim()},
      options: const HttpRequestOptions(requiresAuth: false),
    );
  }

  /// Consumes an emailed reset token and sets the new password. See #45.
  ///
  /// Unauthenticated, like the request that sent the email: the token is the credential.
  Future<void> confirmPasswordReset(String token, String password) async {
    await _client.put(
      '/api/v2/auth/reset-password',
      body: {'token': token, 'password': password},
      options: const HttpRequestOptions(requiresAuth: false),
    );
  }

  Future<void> logout() async {
    try {
      await _client.post('/api/v2/auth/logout');
    } catch (_) {}
    await tokenStorage.clearTokens();
  }
}

final AuthApi authApi = AuthApi();
