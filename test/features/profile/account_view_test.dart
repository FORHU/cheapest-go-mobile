import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/features/profile/views/account_view.dart';
import 'package:cheapest_go_mobile/features/profile/components/confirm_email_box.dart';
import 'package:cheapest_go_mobile/shared/account/account_details.dart';
import 'package:cheapest_go_mobile/shared/alerts/price_alerts.dart';
import 'package:cheapest_go_mobile/shared/errors/api_error.dart';
import 'package:cheapest_go_mobile/shared/lib/http.dart';
import 'package:cheapest_go_mobile/shared/saved/saved_trips_store.dart';

import '../../test_helpers.dart';

/// My Account, as V2's `/account` lays it out: four tabs.
void main() {
  late SavedTripsStore originalSaved;
  late PriceAlertsApi originalAlerts;
  late AccountDetailsApi originalDetails;
  late _FakeDetails details;
  late _FakeHttp http;

  setUp(() {
    originalSaved = savedTripsStore;
    originalAlerts = priceAlertsApi;
    originalDetails = accountDetailsApi;
    accountDetailsApi = details = _FakeDetails();
    http = _FakeHttp();
    savedTripsStore = SavedTripsStore(client: http);
    priceAlertsApi = PriceAlertsApi(client: http);
  });

  tearDown(() {
    savedTripsStore = originalSaved;
    priceAlertsApi = originalAlerts;
    accountDetailsApi = originalDetails;
  });

  testWidgets('profile tab shows the account and sends a reset link on request', (tester) async {
    var resets = 0;
    await pumpScreen(
      tester,
      AccountView(
        email: 'clyde@example.com',
        displayName: 'Clyde',
        onChangePassword: () async => resets++,
        onDeleted: () {},
      ),
    );

    expect(find.text('Saved Trips'), findsOneWidget);
    expect(find.text('Price Alerts'), findsOneWidget);
    expect(find.text('clyde@example.com'), findsWidgets);

    await tester.tap(find.text('Change Password'));
    await tester.pumpAndSettle();

    expect(resets, 1);
    expect(find.textContaining('clyde@example.com'), findsWidgets);
  });

  testWidgets('saved tab lists the shortlist, flights included, and removes a row', (tester) async {
    await pumpScreen(
      tester,
      AccountView(email: 'a@b.c', displayName: 'A', onChangePassword: () async {}, onDeleted: () {}, initialTab: 2),
    );

    expect(find.text('Bayside Grand Manila'), findsOneWidget);
    expect(find.text('MNL → ICN · 2027-01-10'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove from saved').first);
    await tester.pumpAndSettle();

    expect(http.deleted, ['/api/v2/bookings/saved-trips/row-hotel']);
    expect(find.text('Bayside Grand Manila'), findsNothing);
  });

  testWidgets('alerts tab lists each watched route and deletes one', (tester) async {
    await pumpScreen(
      tester,
      AccountView(email: 'a@b.c', displayName: 'A', onChangePassword: () async {}, onDeleted: () {}, initialTab: 3),
    );

    expect(find.text('MNL → ICN'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete alert'));
    await tester.pumpAndSettle();

    expect(http.deleted, ['/api/v2/price-alerts/a1']);
    expect(find.text('MNL → ICN'), findsNothing);
  });

  group('deleting the account', () {
    var left = 0;

    Future<void> open(WidgetTester tester) async {
      left = 0;
      await pumpScreen(
        tester,
        AccountView(email: 'a@b.c', displayName: 'A', onChangePassword: () async {}, onDeleted: () => left++),
      );
      await tester.scrollUntilVisible(find.text('Delete my account'), 200, scrollable: find.byType(Scrollable).last);
      await tester.pumpAndSettle();
    }

    FilledButton button(WidgetTester tester) => tester.widget<FilledButton>(
      find.ancestor(of: find.text('Delete my account'), matching: find.bySubtype<FilledButton>()),
    );

    Future<void> tick(WidgetTester tester) async {
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
    }

    Future<void> submit(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Delete my account'));
      await tester.tap(find.text('Delete my account'));
      await tester.pumpAndSettle();
    }

    testWidgets('waits for the box and the password, then says it is done before leaving', (tester) async {
      await open(tester);
      expect(button(tester).onPressed, isNull);
      await tick(tester);
      expect(button(tester).onPressed, isNull, reason: 'The password is still missing.');
      await tester.enterText(find.byType(TextFormField), 'secret123');
      await tester.pumpAndSettle();
      await submit(tester);

      expect(details.deletes, ['secret123']);
      expect(find.text('Your account has been deleted.'), findsOneWidget);
      expect(left, 0);
      await tester.tap(find.text('Go to the home page'));
      expect(left, 1);
    });

    testWidgets('an account made through Google has no password to enter', (tester) async {
      details.hasPassword = false;
      await open(tester);
      expect(find.byType(TextFormField), findsNothing);
      await tick(tester);
      await submit(tester);
      expect(details.deletes, [null]);
    });

    testWidgets('a wrong password is said in words, and nothing is lost', (tester) async {
      details.refusal = ApiError('Password is incorrect', status: 400, code: 'INVALID_CREDENTIALS');
      await open(tester);
      await tick(tester);
      await tester.enterText(find.byType(TextFormField), 'nope');
      await tester.pumpAndSettle();
      await submit(tester);
      expect(find.text('That password is incorrect.'), findsOneWidget);
      expect(find.text('Delete my account'), findsOneWidget);
    });
  });

  testWidgets('an address never confirmed can be, with a code; a confirmed one asks nothing', (tester) async {
    final view = AccountView(email: 'a@b.c', displayName: 'A', onChangePassword: () async {}, onDeleted: () {});
    await pumpScreen(tester, view);
    expect(find.byType(ConfirmEmailBox), findsNothing);

    await tester.pumpWidget(const SizedBox());
    details.emailVerified = false;
    await pumpScreen(tester, view);
    expect(find.text('Confirm your email address'), findsOneWidget);
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    expect(details.starts, ['en']);

    Future<void> enter(String code) async {
      await tester.enterText(find.byType(TextField).first, code);
      await tester.ensureVisible(find.text('Confirm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
    }

    await enter('000000');
    expect(find.text('That code isn’t right. 4 tries left.'), findsOneWidget);
    await enter('123456');
    await tester.drag(find.byType(ListView).last, const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.text('Your email address is confirmed.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}

class _FakeDetails extends AccountDetailsApi {
  bool? hasPassword = true;
  bool? emailVerified = true;
  ApiError? refusal;
  final deletes = <String?>[];
  final starts = <String>[];
  final codes = <String>[];

  @override
  Future<({bool? hasPassword, bool? emailVerified})> get() async =>
      (hasPassword: hasPassword, emailVerified: emailVerified);

  @override
  Future<bool> startEmailConfirmation(String locale) async {
    starts.add(locale);
    return false;
  }

  @override
  Future<void> confirmEmail(String code) async {
    codes.add(code);
    if (code != '123456') {
      throw ApiError('x', status: 400, code: 'CODE_INVALID', body: const {'attemptsLeft': 4});
    }
  }

  @override
  Future<void> deleteAccount({String? password}) async {
    deletes.add(password);
    if (refusal case final error?) throw error;
  }
}

class _FakeHttp implements HttpClientAdapter {
  final deleted = <String>[];

  @override
  Future<dynamic> get(String url, {HttpRequestOptions? options}) async {
    if (url.contains('price-alerts')) {
      return {
        'success': true,
        'data': [
          {'id': 'a1', 'origin': 'MNL', 'destination': 'ICN', 'target_price': 199, 'created_at': '2026-12-01T00:00:00Z'},
        ],
      };
    }
    return {
      'trips': [
        {
          'id': 'row-hotel',
          'type': 'hotel',
          'title': 'Bayside Grand Manila',
          'price': '138.00',
          'currency': 'usd',
          'deep_link': '/property/MOCK-MNL-001',
          'snapshot': {'hotelId': 'MOCK-MNL-001'},
        },
        {
          'id': 'row-flight',
          'type': 'flight',
          'title': 'MNL → ICN · 2027-01-10',
          'deep_link': '/flights/search?from=MNL&to=ICN',
          'snapshot': {'offerId': 'off_1', 'provider': 'duffel'},
        },
      ],
    };
  }

  @override
  Future<dynamic> delete(String url, {Object? body, HttpRequestOptions? options}) async {
    deleted.add(url);
    return {'success': true};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
