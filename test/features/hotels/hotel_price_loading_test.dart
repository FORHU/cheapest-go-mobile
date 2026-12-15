import 'dart:async';
import 'dart:convert';

import 'package:cheapest_go_mobile/features/hotels/components/stay_list_card.dart';
import 'package:cheapest_go_mobile/features/hotels/components/stay_map.dart';
import 'package:cheapest_go_mobile/features/hotels/views/hotel_results_view.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/catalog/api_travel_catalog.dart';
import 'package:cheapest_go_mobile/shared/lib/http.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _HotelStream extends HttpClientAdapter {
  final frames = StreamController<String>();

  @override
  Future<EventLines> openEventStream(String url, {String method = 'GET', Object? body,
      HttpRequestOptions options = const HttpRequestOptions()}) async =>
      EventLines(frames.stream, () {});

  Future<void> send(WidgetTester tester, Map<String, Object?> event) async {
    frames.add('data: ${jsonEncode(event)}');
    await tester.pump();
    await tester.pump();
  }
}

void main() {
  const checking = 'Checking availability and prices';
  Future<_HotelStream> start(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final stream = _HotelStream();
    addTearDown(stream.frames.close);
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Scaffold(body: HotelResultsView(catalog: ApiTravelCatalog(client: stream))),
    ));
    await tester.pump();
    await stream.send(tester, {'type': 'hotels', 'source': 'catalog', 'data': [
      {'id': 'a', 'name': 'First stay', 'lat': 14.59, 'lng': 120.98, 'price': 100},
      {'id': 'b', 'name': 'Second stay', 'lat': 14.5901, 'lng': 120.9801},
    ]});
    expect(find.text(checking), findsOneWidget);
    expect(find.byType(StayMap), findsNothing);
    expect(find.byType(StayListCard), findsNothing);
    return stream;
  }

  testWidgets('waits for the first rate, then streams only priced map pins and list cards', (tester) async {
    final stream = await start(tester);
    await stream.send(tester, {'type': 'prices', 'data': [
      {'hotelId': 'b', 'price': 0},
    ]});
    expect(find.text(checking), findsOneWidget);
    expect(find.byType(StayMap), findsNothing);
    await stream.send(tester, {'type': 'prices', 'data': [
      {'hotelId': 'a', 'price': 125, 'currency': 'USD',
        'roomTypes': [{'price': 0}, {'price': 125}]},
    ]});
    expect(find.text(checking), findsNothing);
    final pins = tester.widget<StayMap>(find.byType(StayMap)).hotels;
    expect(pins.map((h) => h.id), ['a']);
    expect(pins.single.fromRate, 125);

    await tester.tap(find.byIcon(Icons.format_list_bulleted_rounded));
    await tester.pump();
    expect(find.byType(StayListCard), findsOneWidget);
    expect(find.text('Second stay'), findsNothing);
    await stream.send(tester, {'type': 'prices', 'data': [
      {'hotelId': 'b', 'price': 95, 'currency': 'USD'},
    ]});
    expect(find.byType(StayListCard), findsNWidgets(2));
    await stream.send(tester, {'type': 'done', 'totalCount': 2});
    expect(find.text(checking), findsNothing);
  });

  for (final failed in [false, true]) {
    testWidgets('a search without rates finishes as ${failed ? 'unavailable' : 'empty'}', (tester) async {
      final stream = await start(tester);
      await stream.send(tester, {'type': 'done', 'totalCount': 0, 'tgxFailed': failed});
      expect(find.text(checking), findsNothing);
      expect(find.byType(StayMap), findsNothing);
      expect(find.text(failed ? 'We could not reach our hotel partners just now.' :
          'No accommodations found'), findsOneWidget);
    });
  }
}
