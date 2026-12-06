import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http_pkg;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cheapest_go_mobile/shared/catalog/api_travel_catalog.dart';
import 'package:cheapest_go_mobile/shared/lib/http.dart';

/// A search that breaks must not be drawn as a city with no hotels.
///
/// Found on a Galaxy Note 10+ on 2026-12-04: a Manila search showed "No accommodations found"
/// while the same payload, replayed against the same production endpoint, answered with 1278
/// stays. Nothing was logged, nothing threw, and the screen's own failure state — added in #73
/// for a search that throws — never ran, because this search did not throw. It resolved, with
/// an empty list, and an empty list reads as an empty city.
///
/// Two holes let that through, and both are closed here: the first batch resolved the search
/// even when it carried nothing, and a stream that ended holding none of the stays the server
/// said it had reported success.

/// Serves `frames` as an event stream, and 404s anything else so the offline path is reachable.
HttpClientAdapter streamOf(List<Map<String, Object?>> frames) => HttpClientAdapter(
      client: MockClient((request) async {
        if (!request.url.path.contains('/hotels/search/stream')) {
          return http_pkg.Response('{}', 404);
        }
        final body = frames.map((f) => 'data: ${jsonEncode(f)}\n\n').join();
        return http_pkg.Response(body, 200, headers: {'content-type': 'text/event-stream'});
      }),
    );

Map<String, Object?> stay(String id) => {
      'id': id,
      'name': 'Hotel $id',
      'price': 1000,
      'lat': 14.6,
      'lng': 120.98,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// The shape the phone actually hit: frames arrive, none of them carries a usable stay, and
  /// `done` states a count that says they should have.
  test('a search that loses every stay the server sent is a failure, not an empty city', () async {
    final catalog = ApiTravelCatalog(
      client: streamOf([
        {'type': 'hotels', 'data': <Object?>[]},
        {'type': 'done', 'totalCount': 196, 'collecting': false},
      ]),
    );

    await expectLater(catalog.fetchHotels('MNL'), throwsA(isA<StateError>()));
  });

  /// And the honest empty answer still reads as one, or every quiet city becomes an outage.
  test('a city the server says has nothing comes back empty, not as an error', () async {
    final catalog = ApiTravelCatalog(
      client: streamOf([
        {'type': 'hotels', 'data': <Object?>[]},
        {'type': 'done', 'totalCount': 0, 'collecting': false},
      ]),
    );

    expect(await catalog.fetchHotels('MNL'), isEmpty);
  });

  /// The first batch used to resolve the search whatever it held. An empty one put "no
  /// accommodations found" on screen while the supplier phases were still to come — and left it
  /// there, because nothing later can un-answer an answered future.
  test('an empty first batch does not answer a search that is still running', () async {
    final catalog = ApiTravelCatalog(
      client: streamOf([
        {'type': 'hotels', 'data': <Object?>[]},
        {'type': 'hotels', 'data': [stay('a'), stay('b')]},
        {'type': 'done', 'totalCount': 2, 'collecting': false},
      ]),
    );

    expect((await catalog.fetchHotels('MNL')).map((h) => h.id), ['a', 'b']);
  });

  /// A first batch with stays in it still settles the search immediately — that is the whole
  /// point of the stream, and waiting for `done` would hand back the fifteen seconds it saves.
  test('a first batch with stays answers at once', () async {
    final catalog = ApiTravelCatalog(
      client: streamOf([
        {'type': 'hotels', 'data': [stay('a')]},
        {'type': 'done', 'totalCount': 1, 'collecting': false},
      ]),
    );

    expect((await catalog.fetchHotels('MNL')).single.id, 'a');
  });

  /// `totalCount` arriving as a string must not take the search down with a cast error — the
  /// class of failure this whole test file exists to report.
  test('a count the server sends as text is read, not thrown on', () async {
    final catalog = ApiTravelCatalog(
      client: streamOf([
        {'type': 'hotels', 'data': <Object?>[]},
        {'type': 'done', 'totalCount': '42', 'collecting': false},
      ]),
    );

    await expectLater(catalog.fetchHotels('MNL'), throwsA(isA<StateError>()));
  });

  /// A count that is neither a number nor a numeric string is simply unknown, and an unknown
  /// count cannot accuse the client of losing anything.
  test('an unreadable count leaves the empty answer standing', () async {
    final catalog = ApiTravelCatalog(
      client: streamOf([
        {'type': 'hotels', 'data': <Object?>[]},
        {'type': 'done', 'totalCount': 'lots', 'collecting': false},
      ]),
    );

    expect(await catalog.fetchHotels('MNL'), isEmpty);
  });
}
