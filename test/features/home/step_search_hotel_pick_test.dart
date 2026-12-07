import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cheapest_go_mobile/app/theme/app_theme.dart';
import 'package:cheapest_go_mobile/features/home/views/home_view.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/search/destinations_api.dart';
import 'package:cheapest_go_mobile/shared/stores/trip_search_store.dart';
import 'package:cheapest_go_mobile/features/home/components/step_parts.dart';
import 'package:cheapest_go_mobile/features/hotels/components/stay_map.dart';
import 'package:cheapest_go_mobile/features/hotels/views/hotel_results_view.dart';
import 'package:cheapest_go_mobile/shared/catalog/travel_catalog.dart';

/// Typing a hotel's name and tapping it.
///
/// The destinations endpoint began offering properties beside places. Mobile treated every row
/// as somewhere to search, so picking "Casa La El Baguio" ran a stay search for a town of that
/// name and found nothing — the suggestion arrived, and choosing it went nowhere useful.
///
/// A named search opens the selected property's map card.
class _StubApi extends DestinationsApi {
    @override
    Future<List<DestinationSuggestion>?> search(
        String query, {
        bool forFlights = false,
        int limit = 8,
    }) async =>
        [
            const DestinationSuggestion(
                id: '13143275',
                kind: DestinationKind.hotel,
                name: 'Casa La El Baguio',
                city: 'Baguio, PH',
                countryCode: 'PH',
            ),
            if (query == 'Twin Hotel') ...[
                for (final city in ['Cebu', 'Manila'])
                    DestinationSuggestion(id: city, kind: DestinationKind.hotel, name: 'Twin Hotel', city: city),
            ],
            const DestinationSuggestion(
                id: 'place.820403',
                kind: DestinationKind.city,
                name: 'Baguio',
                city: 'Baguio, Philippines',
                countryCode: 'PH',
            ),
        ];

    @override
    Future<List<DestinationSuggestion>> trending() async => const [];
}

class _Catalog extends MockTravelCatalog {
    int requests = 0;
    bool available = true;

    @override
    Future<Hotel?> fetchHotel(String id, {DateTime? checkIn, DateTime? checkOut, int? adults, int children = 0}) async {
        expect(id, '13143275');
        expect(checkIn, tripSearchStore.checkIn);
        expect(checkOut, tripSearchStore.checkOut);
        expect(adults, tripSearchStore.adults);
        expect(children, tripSearchStore.children);
        requests++;
        return Hotel(id: id, name: 'Casa La El Baguio', area: 'Baguio', airportCode: 'MNL',
            distanceKm: 0, distanceFrom: '', reviews: 0, score: 0, tags: const [],
            latitude: 16.41, longitude: 120.59, images: const ['assets/hotels/h01.webp'],
            rooms: available ? const [Room(id: 'std', name: 'Standard', meta: '', nightlyRate: 2418)] : []);
    }
}

void main() {
    TestWidgetsFlutterBinding.ensureInitialized();

    late DestinationsApi original;
    late _Catalog catalog;

    setUp(() {
        SharedPreferences.setMockInitialValues({});
        original = destinationsApi;
        destinationsApi = _StubApi();
        catalog = _Catalog();
    });

    tearDown(() => destinationsApi = original);

    /// The real route takes the id in its path, so the stand-in reads it back out: asserting
    /// "a property page opened" without checking which property would pass on the wrong one.
    GoRouter buildRouter() => GoRouter(
            initialLocation: '/',
            routes: [
                GoRoute(path: '/', builder: (_, _) => const Scaffold(body: HomeView())),
                GoRoute(
                    path: '/hotel/:id',
                    builder: (_, state) => Scaffold(
                        body: Text('property:${state.pathParameters['id']}'),
                    ),
                ),
                GoRoute(path: '/hotels', builder: (_, state) =>
                    Scaffold(body: HotelResultsView(catalog: catalog,
                        hotelId: state.uri.queryParameters['hotelId'], hotelName: state.uri.queryParameters['destination']))),
            ],
        );

    Future<void> typeHotelName(WidgetTester tester) async {
        tester.view.physicalSize = const Size(390 * 3, 900 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(MaterialApp.router(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            theme: AppTheme.light,
            routerConfig: buildRouter(),
        ));
        await tester.pumpAndSettle();

        await tester.tap(find.byType(TextField).first);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, 'casa la el baguio');
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, Finder target) async {
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
    }

    testWidgets('Search opens the chosen property with the chosen dates and party', (tester) async {
        await typeHotelName(tester);
        await tap(tester, find.text('Casa La El Baguio'));
        expect(find.text('property:13143275'), findsNothing);
        await tap(tester, find.byTooltip('Next: dates'));
        await tap(tester, find.byTooltip('Next month'));
        final calendar = find.byType(MonthCalendar);
        await tap(tester, find.descendant(of: calendar, matching: find.text('12')));
        await tap(tester, find.descendant(of: calendar, matching: find.text('15')));
        await tap(tester, find.text('Next: guests'));
        await tap(tester, find.byTooltip('More children'));
        await tap(tester, find.text('Search stays'));
        final map = tester.widget<StayMap>(find.byType(StayMap));
        expect(map.hotels.single.id, '13143275');
        expect(map.selectedId, '13143275');
        expect(map.card!.hotel!.fromRate, 2418);
        expect(catalog.requests, 1);
        expect(tripSearchStore.nights, 3);
        expect(tripSearchStore.children, 1);
        map.onOpen(map.hotels.single);
        await tester.pumpAndSettle();
        expect(find.text('property:13143275'), findsOneWidget);
    });

    testWidgets('a named hotel with no rooms leaves the card closed', (tester) async {
        catalog.available = false;
        await tester.pumpWidget(MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: HotelResultsView(catalog: catalog, hotelId: '13143275', hotelName: 'Casa La El Baguio')),
        ));
        await tester.pumpAndSettle();
        expect(find.byType(StayMap), findsNothing);
        expect(find.text('No rooms available for the selected dates.'), findsOneWidget);
    });

    testWidgets('keyboard Search accepts a unique exact hotel and leaves duplicates for selection', (tester) async {
        await typeHotelName(tester);
        final field = find.byType(TextField).first;
        await tester.enterText(field, 'Twin Hotel');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
        expect(find.byType(MonthCalendar), findsNothing);
        expect(find.text('Cebu'), findsWidgets);
        await tester.enterText(field, 'Casa La El Baguio');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
        expect(find.byType(MonthCalendar), findsOneWidget);
    });

    testWidgets('a place beside it still answers the step rather than navigating', (tester) async {
        await typeHotelName(tester);

        await tester.tap(find.text('Baguio, Philippines'));
        await tester.pumpAndSettle();

        // Still on the stage, with the question answered — not sent anywhere.
        expect(find.text('property:13143275'), findsNothing);
        expect(find.byType(HomeView), findsOneWidget);
    });
}
