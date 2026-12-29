import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cheapest_go_mobile/features/flights/api/flights_api.dart';
import 'package:cheapest_go_mobile/features/flights/components/chosen_outbound.dart';
import 'package:cheapest_go_mobile/features/flights/components/flight_card.dart';
import 'package:cheapest_go_mobile/features/flights/lib/round_trip.dart';
import 'package:cheapest_go_mobile/features/flights/views/flight_checkout_view.dart';
import 'package:cheapest_go_mobile/features/flights/views/flight_search_view.dart';
import 'package:cheapest_go_mobile/shared/stores/trip_search_store.dart';

import '../../test_helpers.dart';
import 'fixtures.dart';

/// A round trip chosen a flight at a time, as the web does since app-v2 #184 and #185.
void main() {
  const gone = RevalidateResult(priceChanged: false, offerExpired: true);

  group('rules', () {
    final a1 = roundTripOffer(id: 'a1', total: 300);
    final a2 = roundTripOffer(id: 'a2', total: 250, back: 'PR469', backAt: '18:00', refundable: true);
    final b1 = roundTripOffer(id: 'b1', total: 280, out: '5J188', outAt: '10:00');

    test('a round trip holds two flights', () {
      expect(isRoundTripOffer(a1), isTrue);
      expect(isRoundTripOffer(sampleOffers().first), isFalse);
    });

    test('a leg is that flight alone, at the whole trip\'s price', () {
      final back = offerLeg(a2, FlightLeg.inbound);
      expect(back.segments.single.flightNumber, 'PR469');
      expect(back.segments.single.segmentIndex, 0);
      expect(back.sliceDurations, [250]);
      expect(back.price.total, 250);
      expect(back.offerId, 'a2');
    });

    test('each outbound once, at its cheapest', () {
      expect(cheapestPerOutbound([a1, a2, b1]).map((o) => o.offerId), ['a2', 'b1']);
    });

    test('the panel counts an outbound refundable when any of its fares is', () {
      final cheapNoRefund = roundTripOffer(id: 'a3', total: 200, back: 'PR471');
      expect(outboundsForPanel([a2, cheapNoRefund, b1]).map((o) => o.refundable), [true, false]);
    });

    test('a new price moves each traveller\'s share with the total', () {
      expect(a1.withTotal(330).price.pricePerAdult, closeTo(330, 0.001));
    });
  });

  group('screen', () {
    late FakeFlightsApi api;
    final original = flightsApi;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      api = FakeFlightsApi(
        offers: [
          roundTripOffer(id: 'a1', total: 300),
          roundTripOffer(id: 'a2', total: 250, back: 'PR469', backAt: '18:00'),
          roundTripOffer(id: 'b1', total: 280, out: 'PR468', outAt: '10:00'),
        ],
      );
      flightsApi = api;
    });
    tearDown(() => flightsApi = original);

    const search =
        '/flights/search?origin=Manila%20(MNL)&destination=Seoul%20(ICN)&depart=2099-12-03&return=2099-12-10&tripType=round-trip&adults=1';

    Future<void> open(WidgetTester tester) async {
      await pumpApp(tester, location: search);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
    }

    List<String> cards(WidgetTester tester) =>
        tester.widgetList<FlightCard>(find.byType(FlightCard)).map((c) => c.offer.offerId).toList();

    Future<void> pickFirst(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Select').first);
      await tester.tap(find.text('Select').first);
      await tester.pumpAndSettle();
    }

    testWidgets('asks for the outbound first, each once, from its lowest price', (tester) async {
      await open(tester);
      expect(api.searches.single['returnDate'], '2099-12-10');
      expect(find.textContaining('Choose your outbound flight'), findsOneWidget);
      expect(cards(tester), ['a2', 'b1']);
      expect(find.text('2 flights found'), findsOneWidget);
      expect(find.text('From'), findsNWidgets(2));
      expect(find.text(r'$250'), findsOneWidget);
      expect(api.revalidated, isEmpty, reason: 'Outbounds are not checked in advance.');
    });

    testWidgets('then the returns sold with it, checked with the airline, and checkout for the pair', (tester) async {
      api.revalidateFor['a1'] = const RevalidateResult(priceChanged: true, newPrice: 310, offerExpired: false);
      api.revalidateFor['a2'] = const RevalidateResult(priceChanged: false, newPrice: 250, offerExpired: false);
      await open(tester);
      await pickFirst(tester);

      expect(find.byType(ChosenOutbound), findsOneWidget);
      expect(find.textContaining('Choose your return flight'), findsOneWidget);
      expect(find.text('Flights to Manila'), findsOneWidget);
      expect(cards(tester), ['a2', 'a1']);
      expect(api.revalidated, ['a2', 'a1']);
      expect(find.text(r'$310'), findsOneWidget, reason: 'The card shows the price that moved.');
      expect(api.searches, hasLength(1), reason: 'Moving between the steps is not a new search.');

      await pickFirst(tester);
      expect(api.revalidated, hasLength(2), reason: 'Checked a moment ago: not asked again.');
      final params = tester.widget<FlightCheckoutView>(find.byType(FlightCheckoutView)).params;
      expect(params['offerId'], 'a2');
      expect(params['origin'], 'MNL');
      expect(params['destination'], 'ICN', reason: 'Not MNL → MNL.');
    });

    testWidgets('says it is checking while the airline answers, and stops waiting after eight seconds', (tester) async {
      api.holdRevalidate = Completer<void>();
      await open(tester);
      await tester.tap(find.text('Select').first);
      await tester.pump();
      expect(find.byType(FlightCard), findsNothing);
      expect(find.text('Checking the fare is still available…'), findsWidgets);
      await tester.pump(const Duration(seconds: 9));
      expect(find.byType(FlightCard), findsNWidgets(2));
      api.holdRevalidate!.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('a sold-out return is not shown', (tester) async {
      api.revalidateFor['a2'] = gone;
      await open(tester);
      await pickFirst(tester);
      expect(cards(tester), ['a1']);
    });

    testWidgets('an outbound with no returns left goes, and says why; the next pick clears the note', (tester) async {
      api.revalidateFor['a1'] = gone;
      api.revalidateFor['a2'] = gone;
      await open(tester);
      await pickFirst(tester);
      expect(find.textContaining('Choose your outbound flight'), findsOneWidget);
      expect(cards(tester), ['b1']);
      expect(find.text('That fare is no longer available'), findsOneWidget);
      expect(api.searches, hasLength(1));

      await pickFirst(tester);
      expect(find.text('That fare is no longer available'), findsNothing);
      expect(find.textContaining('Choose your return flight'), findsOneWidget);
    });

    testWidgets('nothing left at all is a new search', (tester) async {
      api.revalidateResult = gone;
      api.offers = [roundTripOffer(id: 'a1', total: 300)];
      await open(tester);
      await tester.tap(find.text('Select').first);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(api.searches, hasLength(2));
      expect(find.text('That fare is no longer available'), findsOneWidget);
    });

    testWidgets('Change and the phone\'s Back both return to the outbounds, without leaving', (tester) async {
      await open(tester);
      await pickFirst(tester);
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      expect(cards(tester), ['a2', 'b1']);

      await pickFirst(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(FlightSearchView), findsOneWidget);
      expect(cards(tester), ['a2', 'b1']);
      expect(api.searches, hasLength(1));
    });

    testWidgets('the home search hands over the return date and the children', (tester) async {
      tripSearchStore
        ..setOrigin('MNL')
        ..setAirport('ICN')
        ..setFlightDates(DateTime(2099, 12, 3), DateTime(2099, 12, 10))
        ..setChildren(1);
      addTearDown(() => tripSearchStore..setChildren(0)..setFlightDates(DateTime(2099, 12, 3)));
      await pumpApp(tester, location: '/flights');
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(api.searches.single['tripType'], 'round-trip');
      expect(api.searches.single['returnDate'], '2099-12-10');
      expect(tester.widget<FlightSearchView>(find.byType(FlightSearchView)).params['children'], '1');
    });

    test('dates changed for a stay are not a flight\'s return', () {
      final store = TripSearchStore()..setFlightDates(DateTime(2099, 12, 3), DateTime(2099, 12, 10));
      expect(store.flightReturn, DateTime(2099, 12, 10));
      store.setDates(DateTime(2099, 12, 4), DateTime(2099, 12, 6));
      expect(store.flightReturn, isNull);
    });
  });

  testWidgets('dark, in Korean, the return step lays out at phone width', (tester) async {
    final original = flightsApi;
    addTearDown(() => flightsApi = original);
    SharedPreferences.setMockInitialValues({});
    flightsApi = FakeFlightsApi(offers: [roundTripOffer(id: 'a1', total: 300)]);
    await pumpApp(
      tester,
      location: '/flights/search?origin=MNL&destination=ICN&depart=2099-12-03&return=2099-12-10',
      locale: const Locale('ko'),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('선택').first);
    await tester.pumpAndSettle();
    expect(find.byType(ChosenOutbound), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
