import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/app/theme/app_theme.dart';
import 'package:cheapest_go_mobile/features/home/components/step_search.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/search/destinations_api.dart';
import 'package:cheapest_go_mobile/shared/search/popular_airports.dart';

/// Before anything is typed, a flight starts from the traveller's home airport and offers
/// V2's popular airports, as V2's `step-search.tsx` does.
class _NoSearch extends DestinationsApi {
  @override
  Future<List<DestinationSuggestion>> search(String query, {bool forFlights = false, int limit = 8}) async =>
      const [];
}

void main() {
  late DestinationsApi original;

  setUp(() {
    original = destinationsApi;
    destinationsApi = _NoSearch();
  });

  tearDown(() => destinationsApi = original);

  Future<void> toFromStep(WidgetTester tester, {String locale = 'en'}) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: Locale(locale),
      theme: AppTheme.light,
      home: const Scaffold(body: SingleChildScrollView(child: StepSearch(mode: StepMode.flights))),
    ));
    // The trip step, answered the way a traveller answers it.
    final t = lookupAppLocalizations(Locale(locale));
    await tester.tap(find.text(t.search_oneWay));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.search_steps_nextOrigin));
    await tester.pumpAndSettle();
  }

  /// The list is bounded and scrolls, so rows below its fold are not built: count the list.
  int listed(WidgetTester tester) =>
      (tester.widget<ListView>(find.byType(ListView)).childrenDelegate as SliverChildBuilderDelegate).childCount!;

  String fieldText(WidgetTester tester) => tester.widget<TextField>(find.byType(TextField)).controller!.text;

  test('home airport follows the language, as V2 sets it', () {
    expect(homeAirportFor('en').iata, 'MNL');
    expect(homeAirportFor('ko').iata, 'ICN');
    expect(homeAirportFor('ja').iata, 'NRT');
    expect(homeAirportFor('zh').iata, 'MNL');
    expect(kPopularAirports.map((a) => a.iata), ['MNL', 'ICN', 'NRT', 'KIX', 'SIN', 'BKK', 'HKG', 'DPS']);
  });

  testWidgets('the departure step arrives already answered with the home airport', (tester) async {
    await toFromStep(tester);

    expect(fieldText(tester), 'Ninoy Aquino International Airport');
    expect(find.textContaining('selected'), findsOneWidget);
  });

  testWidgets('in Korean it starts from Incheon', (tester) async {
    await toFromStep(tester, locale: 'ko');

    expect(fieldText(tester), 'Incheon International Airport');
  });

  testWidgets('an empty airport field offers the popular airports', (tester) async {
    await toFromStep(tester);

    await tester.enterText(find.byType(TextField), '');
    await tester.pump(const Duration(milliseconds: 300));

    expect(listed(tester), 8);
    expect(find.text('Manila'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Bali'), 100, scrollable: find.byType(Scrollable).last);
    expect(find.text('Bali'), findsOneWidget);
  });

  testWidgets('the arrival list leaves out the airport the flight leaves from', (tester) async {
    await toFromStep(tester);

    // Manila is already the answer; on to the arrival step.
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded).last);
    await tester.pumpAndSettle();

    expect(fieldText(tester), isEmpty);
    expect(listed(tester), 7);
    expect(find.text('Manila'), findsNothing);

    await tester.tap(find.text('Seoul'));
    await tester.pumpAndSettle();
    expect(fieldText(tester), 'Incheon International Airport');
  });
}
