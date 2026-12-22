import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/features/profile/views/account_view.dart';
import 'package:cheapest_go_mobile/shared/alerts/price_alerts.dart';
import 'package:cheapest_go_mobile/shared/lib/http.dart';
import 'package:cheapest_go_mobile/shared/saved/saved_trips_store.dart';

import '../../test_helpers.dart';

/// My Account, as V2's `/account` lays it out: four tabs.
void main() {
  late SavedTripsStore originalSaved;
  late PriceAlertsApi originalAlerts;
  late _FakeHttp http;

  setUp(() {
    originalSaved = savedTripsStore;
    originalAlerts = priceAlertsApi;
    http = _FakeHttp();
    savedTripsStore = SavedTripsStore(client: http);
    priceAlertsApi = PriceAlertsApi(client: http);
  });

  tearDown(() {
    savedTripsStore = originalSaved;
    priceAlertsApi = originalAlerts;
  });

  testWidgets('profile tab shows the account and sends a reset link on request', (tester) async {
    var resets = 0;
    await pumpScreen(
      tester,
      AccountView(
        email: 'clyde@example.com',
        displayName: 'Clyde',
        onChangePassword: () async => resets++,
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
      AccountView(email: 'a@b.c', displayName: 'A', onChangePassword: () async {}, initialTab: 2),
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
      AccountView(email: 'a@b.c', displayName: 'A', onChangePassword: () async {}, initialTab: 3),
    );

    expect(find.text('MNL → ICN'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete alert'));
    await tester.pumpAndSettle();

    expect(http.deleted, ['/api/v2/price-alerts/a1']);
    expect(find.text('MNL → ICN'), findsNothing);
  });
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
