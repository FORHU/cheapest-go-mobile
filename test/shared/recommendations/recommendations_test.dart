import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/shared/lib/http.dart';
import 'package:cheapest_go_mobile/shared/recommendations/recommendation_requests.dart';
import 'package:cheapest_go_mobile/shared/recommendations/recommendations_api.dart';
import 'package:cheapest_go_mobile/shared/recommendations/recommendations_strip.dart';

import '../../test_helpers.dart';

/// "Picked for your trip", against V2's `build-request.ts`, `recommendations.api.ts` and its card.
void main() {
  group('requests', () {
    test('hotel search: the cheapest own stays in the trip currency, by price then id', () {
      final body = hotelSearchRequest(
        destination: 'Seoul',
        countryCode: 'kr',
        checkIn: DateTime(2027, 1, 10),
        checkOut: DateTime(2027, 1, 12),
        adults: 2,
        currency: 'krw',
        locale: 'ko',
        stays: [
          (id: 'b', name: 'B', price: 100, currency: 'KRW', stars: null, rating: 8.4, area: 'Myeongdong'),
          (id: 'a', name: 'A', price: 100, currency: 'KRW', stars: null, rating: null, area: null),
          (id: 'c', name: 'C', price: 50, currency: 'USD', stars: null, rating: null, area: null),
          (id: 'd', name: 'D', price: 0, currency: 'KRW', stars: null, rating: null, area: null),
        ],
      )!;

      expect(body['surface'], 'hotel_search');
      expect(body['trip'], {
        'destination': {'city': 'Seoul', 'countryCode': 'KR'},
        'checkIn': '2027-01-10',
        'checkOut': '2027-01-12',
        'adults': 2,
        'children': 0,
        'currency': 'KRW',
        'locale': 'ko',
      });
      final hotels = (body['ownResults'] as Map)['hotels'] as List;
      expect(hotels.map((h) => h['id']), ['a', 'b']);
      expect(hotels[1], {'id': 'b', 'name': 'B', 'nightlyRate': 100, 'rating': 8.4, 'area': 'Myeongdong'});
      expect(body['limit'], 6);
    });

    test('no destination or no currency asks nothing', () {
      expect(propertyRequest(city: '  ', adults: 2, currency: 'USD', locale: 'en'), isNull);
      expect(propertyRequest(city: 'Bali', adults: 2, currency: 'dollars', locale: 'en'), isNull);
    });

    test('property: never another hotel, four picks, dates only as a valid pair', () {
      final body = propertyRequest(
        city: 'Bali',
        checkIn: DateTime(2027, 1, 12),
        checkOut: DateTime(2027, 1, 10),
        adults: 12,
        currency: 'USD',
        locale: 'fr',
      )!;
      expect(body['want'], isNot(contains('hotel')));
      expect(body['limit'], 4);
      final trip = body['trip'] as Map;
      expect(trip.containsKey('checkIn'), isFalse);
      expect(trip['adults'], 9);
      expect(trip['locale'], 'en');
    });

    test('flight search: a round trip carries its stay dates too', () {
      final body = flightSearchRequest(
        destinationCity: 'Seoul',
        destinationIata: 'icn',
        originIata: 'MNL',
        departDate: DateTime(2027, 1, 10),
        returnDate: DateTime(2027, 1, 15),
        adults: 1,
        currency: 'USD',
        locale: 'en',
        fares: [
          (offerId: 'o1', carrier: 'Asiana', total: 210, stops: 0, durationMinutes: 250, departAt: '2027-01-10T08:00'),
          (offerId: 'o2', carrier: '', total: 190, stops: 0, durationMinutes: 250, departAt: '2027-01-10T09:00'),
        ],
      )!;
      final trip = body['trip'] as Map;
      expect(trip['destination'], {'city': 'Seoul', 'iata': 'ICN'});
      expect(trip['origin'], {'iata': 'MNL'});
      expect(trip['departDate'], '2027-01-10');
      expect(trip['returnDate'], '2027-01-15');
      expect(trip['checkIn'], '2027-01-10');
      expect(((body['ownResults'] as Map)['flights'] as List).map((f) => f['offerId']), ['o1']);
    });
  });

  group('reading picks', () {
    test('keeps what the app can act on, drops the rest', () {
      expect(RecommendedPick.fromJson({'kind': 'esim', 'title': 'Airalo', 'target': {'type': 'external', 'url': 'http://x.test'}}), isNull);
      expect(RecommendedPick.fromJson({'kind': 'spaceship', 'title': 'X', 'target': {'type': 'external', 'url': 'https://x.test'}}), isNull);

      final pick = RecommendedPick.fromJson({
        'kind': 'airport_service',
        'source': 'partner',
        'title': 'Lounge pass',
        'brand': 'Klook',
        'price': {'amount': 25, 'currency': 'usd', 'basis': 'from'},
        'target': {'type': 'external', 'url': 'https://partner.test/x'},
        'sponsored': true,
        'deal': {'endsOn': '2027-01-31', 'code': 'SAVE10', 'terms': null},
      })!;
      expect(pick.kind, PickKind.airportService);
      expect(pick.partner, isTrue);
      expect(pick.price, (amount: 25, currency: 'USD', basis: 'from'));
      expect((pick.target as ExternalTarget).url.host, 'partner.test');
      expect(pick.dealCode, 'SAVE10');
    });

    test('a failed call is no picks, and an answer is reused for ten minutes', () async {
      var now = DateTime(2027, 1, 1, 12);
      final http = _Http();
      final api = RecommendationsApi(client: http, now: () => now);
      final request = {'surface': 'property'};

      expect(await api.fetch(request), hasLength(1));
      expect(await api.fetch(request), hasLength(1));
      expect(http.calls, 1);

      now = now.add(const Duration(minutes: 11));
      await api.fetch(request);
      expect(http.calls, 2);

      expect(await RecommendationsApi(client: _Http(fails: true)).fetch(request), isEmpty);
    });
  });

  group('the strip', () {
    late RecommendationsApi original;

    setUp(() => original = recommendationsApi);
    tearDown(() => recommendationsApi = original);

    testWidgets('shows the picks this page can act on, with the sponsored disclosure', (tester) async {
      recommendationsApi = RecommendationsApi(client: _Http());
      String? opened;
      await pumpScreen(
        tester,
        RecommendationsStrip(request: const {'surface': 'hotel_search'}, onHotel: (id) => opened = id),
      );
      await tester.pumpAndSettle();

      expect(find.text('Picked for your trip'), findsOneWidget);
      expect(find.text('Bayside Grand'), findsOneWidget);
      expect(find.text('Lounge pass'), findsOneWidget);
      // Our own fare needs the flight page's select, which this page does not have.
      expect(find.text('Asiana 08:00'), findsNothing);
      expect(find.text('SPONSORED'), findsOneWidget);
      expect(find.textContaining('Picks marked Sponsored'), findsOneWidget);

      await tester.tap(find.text('View stay'));
      expect(opened, 'H1');
    });

    testWidgets('draws nothing without a request', (tester) async {
      recommendationsApi = RecommendationsApi(client: _Http());
      await pumpScreen(tester, const RecommendationsStrip(request: null));
      await tester.pumpAndSettle();
      expect(find.text('Picked for your trip'), findsNothing);
      expect(find.byType(Card), findsNothing);
    });
  });
}

class _Http implements HttpClientAdapter {
  _Http({this.fails = false});

  final bool fails;
  var calls = 0;

  @override
  Future<dynamic> post(String url, {Object? body, HttpRequestOptions? options}) async {
    calls++;
    expect(url, '/api/v2/recommendations');
    if (fails) throw Exception('429');
    if ((body as Map)['surface'] == 'property') {
      return {
        'picks': [
          {'kind': 'flight', 'source': 'partner', 'title': 'Fares', 'target': {'type': 'external', 'url': 'https://f.test'}, 'sponsored': true},
        ],
      };
    }
    return {
      'requestId': 'r',
      'ranker': 'grok',
      'picks': [
        {'kind': 'hotel', 'source': 'cheapestgo', 'title': 'Bayside Grand', 'reason': 'Cheapest by the bay', 'target': {'type': 'hotel', 'hotelId': 'H1'}, 'sponsored': false, 'price': {'amount': 120, 'currency': 'USD', 'basis': 'nightly'}},
        {'kind': 'flight', 'source': 'cheapestgo', 'title': 'Asiana 08:00', 'target': {'type': 'flight_offer', 'offerId': 'o1'}, 'sponsored': false},
        {'kind': 'airport_service', 'source': 'partner', 'brand': 'Klook', 'title': 'Lounge pass', 'target': {'type': 'external', 'url': 'https://partner.test/x'}, 'sponsored': true},
      ],
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
