import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http_pkg;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cheapest_go_mobile/features/auth/contracts/auth_contract.dart';
import 'package:cheapest_go_mobile/features/auth/api/auth_api.dart';
import 'package:cheapest_go_mobile/features/auth/stores/auth_store.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations_en.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations_ko.dart';
import 'package:cheapest_go_mobile/shared/account/email_code.dart';
import 'package:cheapest_go_mobile/shared/components/code_entry.dart';
import 'package:cheapest_go_mobile/shared/errors/api_error.dart';
import 'package:cheapest_go_mobile/shared/errors/error_router.dart';
import 'package:cheapest_go_mobile/shared/lib/http.dart';

import '../../test_helpers.dart';

const _input = RegisterInput(email: 'jose@example.com', password: 'Passw0rdX', firstName: 'José', lastName: '');

/// Sign-up asks for the emailed code before there is an account, as the web does since
/// app-v2 #195, against api-v2's `/auth/register/start`, `/resend` and `/confirm`.
void main() {
  late List<(String, Map<String, dynamic>)> calls;
  late AuthStore store;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calls = [];
    final client = MockClient((req) async {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      calls.add((req.url.path, body));
      http_pkg.Response json(int status, Object body) => http_pkg.Response(
        jsonEncode(body),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
      return switch (req.url.path) {
        '/api/v2/auth/register/start' => json(202, {'pendingToken': 'tok', 'email': 'jose@example.com'}),
        '/api/v2/auth/register/resend' => json(200, {'email': 'jose@example.com'}),
        '/api/v2/auth/register/confirm' when body['code'] == '654321' => json(201, {
          'user': {'id': 'u1', 'email': 'jose@example.com', 'first_name': 'José', 'role': 'user'},
        }),
        '/api/v2/auth/register/confirm' => json(400, {
          'error': 'CODE_INVALID',
          'message': "That code isn't right.",
          'attemptsLeft': 4,
        }),
        _ => json(404, {'error': 'NOT_FOUND'}),
      };
    });
    store = AuthStore(mock: false, api: AuthApi(client: HttpClientAdapter(client: client)));
  });

  test('no account until the code is right', () async {
    expect(await store.register(_input, t: AppLocalizationsKo()), isTrue);
    expect(store.isAuthenticated, isFalse);
    expect(store.pendingSignup?.email, 'jose@example.com');
    expect(calls.single.$2['locale'], 'ko', reason: 'The code\'s email is written in the app\'s language.');

    await expectLater(store.confirmSignup('123456'), throwsA(isA<ApiError>()));
    expect(store.isAuthenticated, isFalse);

    await store.confirmSignup('654321');
    expect(calls.last.$2, {'pendingToken': 'tok', 'code': '654321'});
    expect(store.user?.email, 'jose@example.com');
    expect(store.pendingSignup, isNull);
  });

  test('survives the app being closed while the person reads their mail, and can start again', () async {
    await store.register(_input);
    final reopened = AuthStore(mock: false);
    await reopened.restorePendingSignup();
    expect(reopened.pendingSignup?.token, 'tok');

    await reopened.cancelSignup();
    final again = AuthStore(mock: false);
    await again.restorePendingSignup();
    expect(again.pendingSignup, isNull);
  });

  test('a sign-up older than a day is not picked up', () async {
    SharedPreferences.setMockInitialValues({
      'cheapestgo_pending_signup': jsonEncode(
        PendingSignup(token: 't', email: 'e', sentAt: DateTime.now().subtract(const Duration(hours: 25))).toJson(),
      ),
    });
    await store.restorePendingSignup();
    expect(store.pendingSignup, isNull);
  });

  test('refusals are said in the reader\'s language, not the API\'s English', () {
    final en = AppLocalizationsEn();
    final wrong = ApiError('x', status: 400, code: 'CODE_INVALID', body: const {'attemptsLeft': 1});
    expect(codeErrorMessage(en, wrong), 'That code isn’t right. 1 try left.');
    expect(codeErrorMessage(en, ApiError('x', code: 'CODE_EXPIRED')), en.auth_code_errorExpired);
    final taken = ApiError('Email already in use', category: ErrorCategory.unknown, status: 409, code: 'EMAIL_TAKEN');
    expect(errorMessage(taken, t: AppLocalizationsKo()), AppLocalizationsKo().auth_toast_emailTaken);
  });

  testWidgets('another code waits a minute, then can be asked for', (tester) async {
    var resent = 0;
    var sentAt = DateTime.now().subtract(const Duration(seconds: 58));
    await pumpScreen(
      tester,
      StatefulBuilder(
        builder: (context, setState) => CodeEntry(
          sentAt: sentAt,
          onConfirm: (_) async {},
          onResend: () async {
            resent++;
            setState(() => sentAt = DateTime.now());
          },
        ),
      ),
    );
    expect(find.textContaining('Send a new code in'), findsOneWidget);

    // The countdown reads the real clock, so the wait is a real one.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2100)));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Send a new code'));
    await tester.pump();
    await tester.pump();
    expect(resent, 1);
    expect(find.text('A new code is on its way.'), findsOneWidget);
    expect(find.textContaining('Send a new code in'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
