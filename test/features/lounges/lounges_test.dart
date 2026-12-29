import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cheapest_go_mobile/features/flights/api/flights_api.dart';
import 'package:cheapest_go_mobile/features/lounges/views/lounges_view.dart';
import 'package:cheapest_go_mobile/shared/lounges/lounge_rules.dart';
import 'package:cheapest_go_mobile/shared/lounges/lounge_widgets.dart';
import 'package:cheapest_go_mobile/shared/lounges/lounges_api.dart';

import '../../test_helpers.dart';
import '../flights/fixtures.dart';
import 'lounge_fixtures.dart';

/// Airport lounges on the screens the web shows them on (app-v2 #175, #182).
void main() {
  late FakeLoungesApi api;
  final original = loungesApi;
  final flights = flightsApi;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    loungesApi = api = FakeLoungesApi([manila()]);
  });
  tearDown(() {
    loungesApi = original;
    flightsApi = flights;
  });

  group('on a flight card', () {
    Future<void> open(WidgetTester tester) async {
      flightsApi = FakeFlightsApi(offers: [
        roundTripOffer(id: 'a', total: 300, terminal: '1'),
        roundTripOffer(id: 'b', total: 320, out: 'PR468', outAt: '10:00', terminal: '3'),
        roundTripOffer(id: 'c', total: 340, out: 'PR470', outAt: '12:00'),
      ]);
      await pumpApp(
        tester,
        location: '/flights/search?origin=Manila%20(MNL)&destination=Seoul%20(ICN)'
            '&depart=2099-12-03&return=2099-12-10&adults=2',
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
    }

    testWidgets('each flight shows its own terminal\'s, one card open at a time', (tester) async {
      await open(tester);
      expect(api.asked.last.airports, ['MNL']);
      expect(api.asked.last.destination, 'ICN');

      final first = find.text('2 lounges in Terminal 1 from \$35');
      final second = find.text('1 lounge in Terminal 3 from \$25');
      await tester.ensureVisible(first);
      await tester.tap(first);
      await tester.pumpAndSettle();
      expect(find.text('Mabuhay'), findsOneWidget);
      expect(find.text('AFTER SECURITY'), findsOneWidget);
      expect(find.textContaining('Not part of your fare'), findsOneWidget);

      await tester.ensureVisible(second);
      await tester.pumpAndSettle();
      await tester.tap(second);
      await tester.pumpAndSettle();
      expect(find.text('Pagsanjan'), findsOneWidget);
      expect(find.text('Mabuhay'), findsNothing);
    });

    testWidgets('compare opens the airport\'s page, for the trip\'s travellers', (tester) async {
      await open(tester);
      final first = find.text('2 lounges in Terminal 1 from \$35');
      await tester.ensureVisible(first);
      await tester.tap(first);
      await tester.pumpAndSettle();
      final compare = find.text('Compare lounges');
      await tester.ensureVisible(compare);
      await tester.pumpAndSettle();
      await tester.tap(compare);
      await tester.pumpAndSettle();
      expect(find.byType(LoungesView), findsOneWidget);
      expect(find.text('Lounges & more in Manila (MNL)'), findsOneWidget);
      expect(find.textContaining('2 travellers'), findsOneWidget);
      // The cheapest, picked until something else is, at two adults' price.
      expect(find.text('From \$50'), findsOneWidget);
      // Asked with a flight, the other kind's are already left out, so none says so.
      expect(find.text('International flights only'), findsNothing);
    });

    testWidgets('a failure draws nothing', (tester) async {
      api.airports = null;
      await open(tester);
      expect(find.textContaining('lounge'), findsNothing);
      expect(find.text('Select'), findsWidgets);
    });
  });

  testWidgets('a booked trip shows each airport it leaves, its own terminal first', (tester) async {
    api.airports = [
      manila(),
      AirportLounges.tryParse({'airport': 'ICN', 'city': 'Seoul', 'lounges': [loungeJson('k', name: 'Matina')]})!,
    ];
    await pumpScreen(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: BookedLounges(
            departures: [
              BookedDeparture(airport: 'MNL', destination: 'ICN', leavesAt: DateTime(2099), terminal: '1'),
              BookedDeparture(airport: 'ICN', destination: 'MNL', leavesAt: DateTime(2099), home: true),
            ],
            frame: (_, title, body) => Column(children: [Text(title), body]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Airport lounges and more'), findsOneWidget);
    expect(find.text('Flying out of Manila (MNL)'), findsOneWidget);
    expect(find.text('Your flight leaves from Terminal 1, so lounges there come first.'), findsOneWidget);
    expect(find.text('Flying home from Seoul (ICN)'), findsOneWidget);
    // Terminal 1's Mabuhay before the cheaper one in Terminal 3.
    expect(
      tester.getTopLeft(find.text('Mabuhay')).dx,
      lessThan(tester.getTopLeft(find.text('Sampaguita')).dx),
    );
    expect(tester.getTopLeft(find.text('Mabuhay')).dy, lessThan(tester.getTopLeft(find.text('Pagsanjan')).dy));
    expect(find.text('Matina'), findsOneWidget);
  });

  group('the page', () {
    testWidgets('filters by terminal, and picking a lounge puts it in the bar', (tester) async {
      await pumpApp(tester, location: '/lounges?airport=MNL&way=out&people=1');
      expect(find.text('4 found'), findsOneWidget);
      expect(find.text('Lowest price at this airport'), findsOneWidget);
      expect(find.text('International flights only'), findsOneWidget);

      // The chip is past the edge of the row of filters.
      await tester.drag(find.text('Filters'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Terminal 1').first);
      await tester.pumpAndSettle();
      expect(find.text('2 found'), findsOneWidget);
      expect(find.text('Lowest price in Terminal 1'), findsOneWidget);
      // Still in the bar, though the filter has taken its card away.
      expect(find.text('Pagsanjan'), findsOneWidget);

      await tester.tap(find.text('Mabuhay'));
      await tester.pumpAndSettle();
      expect(find.text('Pagsanjan'), findsNothing);
      expect(find.text('Mabuhay'), findsNWidgets(2));
    });

    testWidgets('an airport with none says so and offers another', (tester) async {
      await pumpApp(tester, location: '/lounges?airport=CRK&way=in&people=1');
      expect(api.asked.last.landing, isTrue);
      expect(find.text('No lounges to show right now'), findsOneWidget);
      await tester.tap(find.text('Change airport'));
      await tester.pumpAndSettle();
      expect(find.text('Flying out or just landed?'), findsNothing);
      expect(find.text('Search'), findsOneWidget);
    });

    testWidgets('the home tab searches an airport', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.text('Lounges'));
      await tester.pumpAndSettle();
      // Clear of the bottom bar.
      await tester.drag(find.text('Just landed'), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('More people'));
      await tester.pumpAndSettle();
      // No airport yet, so Search asks for one first.
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Manila (MNL)'));
      await tester.pumpAndSettle();
      expect(find.byType(LoungesView), findsOneWidget);
      expect(find.text('2 people'), findsOneWidget);
    });
  });
}
