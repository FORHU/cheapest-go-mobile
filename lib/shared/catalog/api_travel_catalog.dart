import 'dart:async';
import 'dart:convert';
import 'package:cheapest_go_mobile/shared/lib/env.dart' show brandCurrency;
import 'package:cheapest_go_mobile/shared/errors/api_error.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cheapest_go_mobile/shared/catalog/travel_catalog.dart';
import 'package:cheapest_go_mobile/shared/search/destinations_api.dart';
import 'package:cheapest_go_mobile/shared/utils/currency.dart';
import 'package:cheapest_go_mobile/shared/lib/http.dart';

/// Live API-backed catalogue for hotels and flights, talking to `cheapestgo-api-v2`.
///
/// Falls back to local [SharedPreferences] cache when offline, and marks
/// queries with [isOfflineData] so views can display the offline saved results notice.
/// Golf courses, airports and origins delegate to [MockTravelCatalog]; those are reference
/// data this app carries, not inventory a supplier sells.
///
/// **Stays are the supplier's or nothing** — the rule [flights] already followed, extended to
/// hotels in #73. Until then a search the supplier answered with nothing, or could not be
/// asked at all, was filled with the demo catalogue: on a handset that put Manila fixtures,
/// priced and with a Book now button under them, on screen as the results for Seoul, with
/// nothing to say they were not real. A stay shown as bookable has to be one a supplier will
/// honour, and a search that failed has to look different from one that found nothing.
/// How long to wait on a call that goes out to a supplier.
///
/// The default thirty seconds is a sane wait for our own database; it is not one for a live
/// availability search. Measured against production, a cold Manila search took 20.5s, 21.4s
/// and 32.6s — so the third of those was cut off by the client while the server was still
/// working. The answer then landed in the server's cache, which is why pressing **Try again**
/// came back in under a second with 250 stays: nothing had been wrong except the clock. That
/// is the "nothing found, then found" on the released build — a timeout wearing the
/// supplier-outage screen, which is the one message that was definitely not true.
///
/// Ninety seconds, under the hundred the edge allows, so the wait that gives up is the
/// network's rather than one we chose too tight.
const _supplierTimeout = HttpRequestOptions(
  useMobileApiKey: true,
  requiresAuth: false,
  timeout: Duration(seconds: 90),
);

class ApiTravelCatalog implements TravelCatalog {
  ApiTravelCatalog({
    HttpClientAdapter? client,
    SharedPreferences? prefs,
    MockTravelCatalog? mockFallback,
  })  : _client = client ?? http,
        _mock = mockFallback ?? const MockTravelCatalog() {
    _prefs = prefs;
  }

  final HttpClientAdapter _client;
  SharedPreferences? _prefs;
  final MockTravelCatalog _mock;

  final Map<String, List<Hotel>> _hotelsByAirport = {};
  final Map<String, StayAvailability> _availability = {};
  final Map<String, Object> _latestSearch = {};

  @override
  StayAvailability availability(String key) => _availability[key] ?? StayAvailability.complete;

  /// Verified reviews, by hotel code, as the last property fetch returned them.
  final Map<String, List<Review>> _reviewsById = {};
  final Map<String, Hotel> _hotelById = {};
  final Map<String, List<FlightOffer>> _flightsByRoute = {};
  final Map<String, FlightOffer> _flightById = {};
  final Set<String> _offlineKeys = {};

  /// Searches whose answer was only the first supplier round, and how long to wait before
  /// asking again for the whole of it. Cleared as soon as a complete answer arrives.
  final Map<String, Duration> _completionDue = {};

  /// The rest of a search that is still arriving, by search key.
  ///
  /// [fetchHotels] resolves on the first batch, so its future says nothing about the phases
  /// after it. Nothing in the app awaits this — the screen is told through `onUpdate` instead —
  /// but a caller that needs the whole answer rather than the first of it has no other way to
  /// wait, and a test asserting on what was saved for offline is exactly that caller.
  final Map<String, Future<void>> _collecting = {};

  Future<SharedPreferences> _getPrefs() async => _prefs ??= await SharedPreferences.getInstance();

  @override
  List<Airport> airports() => _mock.airports();

  @override
  Airport? airport(String code) => _mock.airport(code);

  @override
  List<Airport> origins() => _mock.origins();

  @override
  Airport? origin(String code) => _mock.origin(code);

  @override
  List<GolfCourse> coursesNear(String airportCode) => _mock.coursesNear(airportCode);

  @override
  GolfCourse? course(String id) => _mock.course(id);

  @override
  List<Hotel> hotelsNear(String airportCode) => _hotelsByAirport[airportCode] ?? const [];

  @override
  Hotel? hotel(String id) => _hotelById[id];

  @override
  List<Review> reviewsFor(String hotelId) => _reviewsById[hotelId] ?? const [];

  // Flights are the airline's or nothing (#47). Stays now follow the same rule (#73); the
  // asymmetry this comment used to describe is gone.
  @override
  List<FlightOffer> flights(String from, String to) => _flightsByRoute['${from}_$to'] ?? const [];

  @override
  FlightOffer? flight(String id) => _flightById[id];

  @override
  bool isOfflineData(String key) => _offlineKeys.contains(key);

  @override
  Duration? completionDue(String key) => _completionDue[key];

  /// Completes once a search has finished arriving; immediately, if none is in flight.
  Future<void> settled(String key) => _collecting[key] ?? Future<void>.value();

  static String _formatDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  static String _countryCode(String country) {
    switch (country.toLowerCase()) {
      case 'philippines':
        return 'PH';
      case 'thailand':
        return 'TH';
      case 'indonesia':
        return 'ID';
      case 'south korea':
        return 'KR';
      case 'singapore':
        return 'SG';
      case 'japan':
        return 'JP';
      case 'malaysia':
        return 'MY';
      case 'vietnam':
        return 'VN';
      case 'taiwan':
        return 'TW';
      case 'hong kong':
        return 'HK';
      default:
        return 'PH';
    }
  }

  @override
  Future<List<Hotel>> fetchHotels(
    String airportCode, {
    DateTime? checkIn,
    DateTime? checkOut,
    int? adults,
    int children = 0,
    DestinationSuggestion? at,
    bool nearby = false,
    void Function()? onUpdate,
  }) async {
    final ap = airport(airportCode) ?? (at == null ? null : airports().first);
    if (ap == null) return const [];

    // What was searched, and where results are filed. A destination is its own bucket: two
    // cities reached through the same airport are two different searches, and keying both on
    // the airport would have the second overwrite the first.
    final key = at?.id ?? airportCode;

    final now = DateTime.now();
    final inDate = checkIn ?? now.add(const Duration(days: 14));
    final outDate = checkOut ?? inDate.add(const Duration(days: 3));

    // A chosen destination brings its own geography, and it must be the only geography in
    // the body. The supplier keys on coordinates ahead of the name: a search carrying
    // `destination: Seoul` beside Manila's lat/lng and `PH` comes back full of Manila
    // hotels, which is what shipped. `_airportCode` holds its `MNL` default through any
    // city pick, because `setDestination` only moves it for a suggestion with an IATA code
    // and a city has none — so the stale pair was the normal case, not an edge one.
    //
    // A destination with no coordinates of its own sends none at all rather than falling
    // back to the airport's. Name-only is what the API is built to answer, and it answers
    // it correctly; borrowing coordinates from somewhere else is how this broke.
    final lat = at != null ? at.latitude : ap.latitude;
    final lng = at != null ? at.longitude : ap.longitude;

    final expand = nearby && at?.canIncludeNearby == true;
    final body = {
      'destination': at?.name ?? ap.city,
      'checkIn': _formatDate(inDate),
      'checkOut': _formatDate(outDate),
      'adults': adults ?? 2,
      'children': children,
      'rooms': 1,
      'lat': ?lat,
      'lng': ?lng,
      if (at == null) 'countryCode': _countryCode(ap.country)
      else if (at.countryCode.isNotEmpty) 'countryCode': at.countryCode,
      'rung': ?at?.searchRung,
      'placeId': ?at?.placeId,
      if (!expand) 'bbox': ?at?.bbox,
      'canonicalCity': ?at?.canonicalCity,
      'cityName': ?at?.canonicalCity,
      'districtName': ?at?.districtName,
      if (at?.searchRung == 'city' && at?.districtName == null) 'cityScope': expand ? 'nearby' : 'city',
      'currency': brandCurrency,
    };

    final snapshot = jsonEncode(body);
    final request = Object();
    _latestSearch[key] = request;
    _hotelsByAirport.remove(key);
    _offlineKeys.remove(key);
    _availability[key] = StayAvailability.checking;
    try {
      return await _streamSearch(key: key, snapshot: snapshot, request: request, at: at,
          body: body, ap: ap, onUpdate: onUpdate);
    } catch (_) {
      // Could not ask at all. Stays saved from an earlier answer to *this same search* are the
      // one honest substitute, and they are marked offline so the screen can say they are not
      // live prices.
    }

    // Attempt loading from SharedPreferences
    final prefs = await _getPrefs();
    if (_latestSearch[key] != request) return const [];
    _availability[key] = StayAvailability.partial;
    final cachedJson = prefs.getString('cheapestgo_cache_hotels_$key');
    if (cachedJson != null && cachedJson.isNotEmpty) {
      try {
        final saved = jsonDecode(cachedJson);
        if (saved is! Map || saved['query'] != snapshot) throw const FormatException('Different search');
        final decoded = saved['hotels'] as List;
        final cachedHotels = decoded
            .map((e) => Hotel.fromJson(e as Map<String, dynamic>))
            .toList();
        _hotelsByAirport[key] = cachedHotels;
        for (final h in cachedHotels) {
          _hotelById[h.id] = h;
        }
        _offlineKeys.add(key);
        return cachedHotels;
      } catch (_) {}
    }

    // Nothing live and nothing saved. Reported as the failure it is, rather than filled with
    // the demo catalogue: the screen can say "we could not look", which is true, instead of
    // "here are ten hotels", which was not (#73).
    throw StateError('Hotel search is unavailable for $key and nothing is saved offline.');
  }

  /// The search as it arrives, instead of all at once when the supplier has finished.
  ///
  /// `/hotels/search` answers only once TravelgateX has, measured on 2026-12-04 against Seoul
  /// at 7–15s. Almost none of that is ours: the same search served from api-v2's cache came
  /// back in 0.2s, so api-v2's own work is about a fiftieth of the wait and the rest is
  /// sitting on the supplier. `/hotels/search/stream` sends the same answer in phases:
  ///
  /// | at      | event  | what                                       |
  /// |---------|--------|--------------------------------------------|
  /// | 0.50 s  | hotels | 954 stays api-v2 already holds, unpriced   |
  /// | 11.47 s | prices | 39 of them priced by the supplier          |
  /// | 11.47 s | remove | 946 the supplier had nothing for           |
  /// | 12.05 s | done   |                                            |
  ///
  /// So the future returned here completes on the first batch — half a second rather than
  /// fifteen — and everything after it reaches the screen through [onUpdate]. That works
  /// because the catalogue, not the view, is where the list lives: `hotelsNear` is what the
  /// results view reads, and it re-reads whenever [onUpdate] fires. app-v2's search page has
  /// consumed this endpoint since before mobile existed; this is the same answer on mobile.
  ///
  /// A stay from the catalogue phase carries no price, so [Hotel.priceKnown] is false and the
  /// card says it is still being priced rather than printing a zero. Most of them are then
  /// removed, which is why saying so matters: 946 of 954 above were never bookable.
  Future<List<Hotel>> _streamSearch({
    required String key,
    required String snapshot,
    required Object request,
    required DestinationSuggestion? at,
    required Map<String, Object?> body,
    required Airport ap,
    void Function()? onUpdate,
  }) async {
    final stream = await _client.openEventStream(
      '/api/v2/hotels/search/stream',
      method: 'POST',
      body: body,
      options: _supplierTimeout,
    );

    /// The last JSON api-v2 sent for each stay, by id.
    ///
    /// Kept so a `prices` or `content` event can be merged into it and the whole stay re-parsed,
    /// rather than a second patching path growing up beside [_parseHotelFromSearch]. One parser,
    /// fed more than once — a price arriving has to produce the same `Hotel` a priced search
    /// would have.
    /// How many stays the server said this search has, from the last `done` frame.
    ///
    /// The difference between an empty city and a broken client. If the server answers with a
    /// count and this side finishes holding none of them, the stays were dropped somewhere
    /// between the socket and [live] — which is a failure, and must not be drawn as though the
    /// city were empty.
    var serverTotal = 0;
    var sawDone = false;
    var incomplete = false;
    var contentOnly = false;

    final raw = <String, Map<String, dynamic>>{};
    final live = <String, Hotel>{};
    final answered = Completer<List<Hotel>>();

    List<Hotel> publish() {
      final list = live.values.toList()
        ..sort((a, b) {
          if (a.priceKnown != b.priceKnown) return a.priceKnown ? -1 : 1;
          return a.distanceKm.compareTo(b.distanceKm);
        });
      if (_latestSearch[key] != request) return list;
      _hotelsByAirport[key] = list;
      _offlineKeys.remove(key);
      // Before the future resolves, resolving it *is* the notification; after, this is the only
      // one there is.
      if (answered.isCompleted) onUpdate?.call();
      return list;
    }

    void absorb(Map<String, dynamic> item) {
      final id = item['hotelId']?.toString() ?? item['id']?.toString();
      if (id == null || id.isEmpty) return;
      final merged = {...?raw[id], ...item};
      raw[id] = merged;
      final h = _parseHotelFromSearch(merged, ap, at: at);
      if (body['bbox'] != null && at != null && h.latitude != null && h.longitude != null &&
          !at.containsCoordinates(h.latitude!, h.longitude!)) {
        live.remove(h.id);
        return;
      }
      live[h.id] = h;
      if (_latestSearch[key] == request) _hotelById[h.id] = h;
    }

    void absorbList(Object? data, {bool catalogOnly = false}) {
      for (final item in (data as List? ?? const [])) {
        if (item is! Map<String, dynamic>) continue;
        if (catalogOnly) {
          // Catalogue rows describe a property. Only supplier frames confirm a rate for these dates.
          final metadata = Map<String, dynamic>.of(item)..remove('price')..remove('roomTypes');
          absorb(metadata);
        } else {
          absorb(item);
        }
      }
    }

    List<Hotel> finish({required bool partial}) {
      live.removeWhere((_, hotel) => !hotel.priceKnown);
      if (_latestSearch[key] == request) {
        _availability[key] = partial ? StayAvailability.partial : StayAvailability.complete;
      }
      return publish();
    }

    Future<void> pump() async {
      final elapsed = Stopwatch()..start();
      try {
        await for (final line in stream.lines.timeout(_supplierTimeout.timeout)) {
          if (_latestSearch[key] != request) {
            if (!answered.isCompleted) answered.complete(const []);
            return;
          }
          if (elapsed.elapsed >= _supplierTimeout.timeout) {
            throw TimeoutException('Hotel search exceeded the supplier deadline.');
          }
          if (!line.startsWith('data: ')) continue;
          final event = jsonDecode(line.substring(6));
          if (event is! Map<String, dynamic>) continue;

          switch (event['type']) {
            // Stays: api-v2's own catalogue first, then any the supplier returned that it did
            // not already hold.
            case 'hotels':
            case 'instant':
              absorbList(event['data'], catalogOnly: event['source'] == 'catalog');
              final list = publish();
              // Only a batch with something in it settles the search. An empty one resolved
              // the future while the supplier phases were still to come, and the screen drew
              // "no accommodations found" over a search that was still running — and kept it
              // there, because nothing later can un-answer an answered future.
              if (list.isNotEmpty && !answered.isCompleted) answered.complete(list);

            // What the supplier charges, for stays already on screen without a price.
            case 'prices':
              absorbList(event['data']);
              final priced = publish();
              if (priced.isNotEmpty && !answered.isCompleted) answered.complete(priced);

            // The supplier had nothing for these dates.
            case 'remove':
              for (final id in (event['ids'] as List? ?? const [])) {
                final s = id.toString();
                live.remove(s);
                raw.remove(s);
              }
              publish();

            // Names and photographs for stays the catalogue held neither for.
            case 'content':
              final patches = event['data'];
              if (patches is Map<String, dynamic>) {
                for (final entry in patches.entries) {
                  final patch = entry.value;
                  if (live.containsKey(entry.key) && patch is Map<String, dynamic>) {
                    absorb({'id': entry.key, ...patch});
                  }
                }
              }
              publish();

            // Off sale, which is a different answer from a city with nothing in it. Returned as
            // the empty list it is; `staysUnderMaintenance` is what the screen reads for the why.
            case 'maintenance':
              final list = finish(partial: false);
              if (!answered.isCompleted) answered.complete(list);
              return;

            case 'error':
              throw StateError(event['message']?.toString() ?? 'Hotel search failed.');

            case 'done':
              sawDone = true;
              incomplete = event['incomplete'] == true || event['tgxFailed'] == true ||
                  event['tgxUnanswered'] == true;
              contentOnly = event['contentPending'] == true;
              serverTotal = _asInt(event['totalCount']) ?? serverTotal;
              if (event['collecting'] == true && !contentOnly) {
                // Legacy streams send the remaining rates and then close without another done.
                if (live.isNotEmpty && !answered.isCompleted) answered.complete(publish());
                break;
              }
              final list = finish(partial: incomplete);
              if (incomplete && list.isEmpty) throw StateError('No supplier rates received.');
              _settle(answered, list, at?.bbox == null ? serverTotal : 0, key);
              if (!incomplete) await _saveOffline(key, snapshot, list);
              if (!contentOnly) return;
          }
        }

        if (!sawDone) throw StateError('Hotel availability stream ended before completion.');
        if (!contentOnly) {
          final whole = finish(partial: incomplete);
          if (incomplete && whole.isEmpty) throw StateError('No supplier rates received.');
          _settle(answered, whole, at?.bbox == null ? serverTotal : 0, key);
          if (!incomplete) await _saveOffline(key, snapshot, whole);
        }
      } catch (err) {
        if (!contentOnly) finish(partial: true);
        if (!answered.isCompleted) answered.completeError(err);
      } finally {
        stream.close();
        // The stream collects every round itself, so there is nothing left for the results view
        // to come back for.
        _completionDue.remove(key);
      }
    }

    // Kept, not dropped: [settled] is how a caller waits for the phases after the first.
    _collecting[key] = pump();
    return answered.future;
  }

  /// An integer from JSON, or null when the value is not one.
  ///
  /// `as num?` throws on a String, and a cast that throws inside the stream loop would take the
  /// whole search down — which is the class of failure this file is being taught to report.
  int? _asInt(Object? v) => switch (v) {
        final num n => n.toInt(),
        final String t => int.tryParse(t),
        _ => null,
      };

  /// Finishes a search, telling an empty city apart from a search whose stays went missing.
  ///
  /// The server states its own count on `done`. If it found stays and this side ends up holding
  /// none of them, they were lost between the socket and the list — a parse that threw, a filter
  /// that took everything, a frame that never arrived. That is a failure and the screen has a
  /// state for it ("we could not reach the suppliers"), which is honest. Resolving with the empty
  /// list instead draws "no accommodations found", which tells a traveller the city is full when
  /// nobody successfully asked it — the same confusion #73 fixed for a search that threw, now
  /// closed for one that quietly returns nothing.
  void _settle(Completer<List<Hotel>> answered, List<Hotel> list, int serverTotal, String key) {
    if (answered.isCompleted) return;
    if (list.isEmpty && serverTotal > 0) {
      debugPrint('[stays] search "$key": server answered $serverTotal stays, none survived');
      answered.completeError(
        StateError('Search for $key answered $serverTotal stays but none reached the list.'),
      );
      return;
    }
    answered.complete(list);
  }

  /// This search's answer, for the next time it cannot be asked.
  ///
  /// Only a complete one. An empty answer would serve "nothing here" back after the supplier
  /// recovers, and a half-collected one would become the city's saved snapshot with nothing to
  /// say it was a third of it.
  Future<void> _saveOffline(String key, String snapshot, List<Hotel> list) async {
    try {
      final prefs = await _getPrefs();
      if (list.isEmpty) {
        await prefs.remove('cheapestgo_cache_hotels_$key');
        return;
      }
      await prefs.setString(
        'cheapestgo_cache_hotels_$key',
        jsonEncode({'query': snapshot, 'hotels': list.map((h) => h.toJson()).toList()}),
      );
    } catch (_) {
      // Saving for later is a convenience; failing to is not this search's problem.
    }
  }

  @override
  Future<Hotel?> fetchHotel(
    String id, {
    DateTime? checkIn,
    DateTime? checkOut,
    int? adults,
    int children = 0,
  }) async {
    final now = DateTime.now();
    final inDate = checkIn ?? now.add(const Duration(days: 14));
    final outDate = checkOut ?? inDate.add(const Duration(days: 3));

    try {
      final res = await _client.get(
        '/api/v2/hotels/property/${Uri.encodeComponent(id)}?checkIn=${_formatDate(inDate)}&checkOut=${_formatDate(outDate)}&adults=${adults ?? 2}&children=$children&currency=$brandCurrency',
        options: _supplierTimeout,
      );

      if (res is Map<String, dynamic>) {
        final content = res['content'] as Map<String, dynamic>?;
        final rawRooms = res['rooms'] as List?;
        final reviews = res['reviews'] as Map<String, dynamic>?;
        // What the search already told us about this stay, to fill fields the property call
        // leaves out. Only what a supplier actually returned — never the demo catalogue (#73).
        final existing = _hotelById[id];

        if (content != null) {
          final images = (content['images'] as List?)?.map((e) => e.toString()).toList() ??
              existing?.images ??
              const [];
          final rooms = <Room>[];
          if (rawRooms != null && rawRooms.isNotEmpty) {
            for (var i = 0; i < rawRooms.length; i++) {
              final r = rawRooms[i];
              if (r is Map<String, dynamic>) {
                // Every way this room can be bought, as api-v2 separated them. Reading only
                // the headline price — which this did until #40 — hides the refundable rate
                // from sale and leaves the traveller choosing rooms when V2 has them
                // choosing terms. See its ADR 0005 and ADR-0007 in the web repo.
                final offers = _parseOffers(r);
                final best = offers.isEmpty ? null : offers.first;
                final nightly = best?.nightlyRate ?? (r['price'] as num?)?.round() ?? (r['gross'] as num?)?.round();
                if (nightly == null || nightly <= 0) continue;
                rooms.add(Room(
                  id: r['id']?.toString() ?? r['offerId']?.toString() ?? '${id}_r$i',
                  name: r['name']?.toString() ?? r['roomName']?.toString() ?? 'Room ${i + 1}',
                  meta: best?.boardName ?? r['boardName']?.toString() ?? 'Room only',
                  nightlyRate: nightly,
                  cancellation: (best?.refundable ?? r['refundable'] == true)
                      ? (r['refundableTag']?.toString() ?? 'Free cancellation')
                      : null,
                  // The room's own pictures, which ETG matches to the room name. `gallery`
                  // is where a provider that owns its content puts them; `roomPhotos` is
                  // what the older builds send, and the web reads both.
                  images: _roomPhotos(r),
                  offers: offers,
                ));
              }
            }
          }

          final updated = Hotel(
            id: id,
            airportCode: existing?.airportCode ?? 'MNL',
            name: content['name']?.toString() ?? existing?.name ?? 'Hotel',
            area: content['city']?.toString() ?? existing?.area ?? 'City',
            distanceKm: existing?.distanceKm ?? 3.0,
            distanceFrom: existing?.distanceFrom ?? 'Terminal',
            score: double.tryParse((reviews?['rating'] ?? content['review_rating'] ??
                content['rating'] ?? content['reviewRating'])?.toString() ?? '') ?? existing?.score ?? 0,
            reviews: (reviews?['reviews_count'] as num?)?.toInt() ??
                (content['reviews'] as num?)?.toInt() ??
                (content['reviewCount'] as num?)?.toInt() ??
                existing?.reviews ??
                0,
            tags: existing?.tags ?? const [],
            // `/hotels/property/:id` states no currency at the top level — it is on the offers,
            // which is why the room rows were right while the header was not. Rebuilding the
            // hotel without it fell back to the catalogue's PHP, so the header read a dollar
            // figure as pesos: ₩1,297 beside rooms priced ₩110,574 (#74).
            currency: rooms
                    .expand((r) => r.offers)
                    .map((o) => o.currency)
                    .firstOrNull ??
                existing?.currency ??
                catalogCurrency,
            rooms: rooms,
            ratesFailed: res['ratesFailed'] == true,
            maintenance: res['maintenance'] == true,
            badge: existing?.badge,
            images: images,
            latitude: _coordinates(content['lat'], content['lng']).$1 ?? existing?.latitude,
            longitude: _coordinates(content['lat'], content['lng']).$2 ?? existing?.longitude,
            amenities: (content['amenities'] as List?)?.map((e) => e.toString()).toList() ??
                existing?.amenities ??
                const [],
            checkInTime: (content['check_in_time'] ?? content['checkInTime'] ?? content['check_in'])?.toString() ?? existing?.checkInTime,
            checkOutTime: (content['check_out_time'] ?? content['checkOutTime'] ?? content['check_out'])?.toString() ?? existing?.checkOutTime,
            groupAmenities: [
              for (final group in (content['amenityGroups'] as List?) ?? const [])
                if (group is Map)
                  for (final key in const ['amenities', 'nonFree'])
                    for (final item in (group[key] as List?) ?? const []) item.toString(),
            ],
            importantInfo: content['additionalInfo']?.toString(),
            address: content['address']?.toString() ?? existing?.address,
            description: content['description']?.toString() ?? existing?.description,
          );
          _hotelById[id] = updated;
          // Verified reviews ride with the property, keyed by the same hotel code. Kept
          // beside the hotel rather than on it: a Hotel is cached to disk and a review is
          // the supplier's text, refetched with the page rather than stored.
          _reviewsById[id] = ((res['reviewItems'] as List?) ?? const [])
              .whereType<Map<String, dynamic>>()
              .map(Review.fromJson)
              .where((r) => r.hasText || (r.headline?.isNotEmpty ?? false))
              .toList();
          return updated;
        }
      }
    } on ApiError catch (error) {
      if (error.status == 404) return null;
      rethrow;
    }
    throw const FormatException('Invalid property response');
  }

  @override
  Future<List<FlightOffer>> fetchFlights(
    String from,
    String to, {
    DateTime? departureDate,
    int? adults,
  }) async {
    final routeKey = '${from}_$to';
    final now = DateTime.now();
    final depDate = departureDate ?? now.add(const Duration(days: 14));

    final body = {
      'origin': from,
      'destination': to,
      'departureDate': _formatDate(depDate),
      'adults': adults ?? 1,
      'cabinClass': 'economy',
      'tripType': 'one-way',
      // Every price in the app is in pesos; the API adds `displayPrice` in PHP to each offer.
      'currency': 'PHP',
    };

    try {
      final res = await _client.post(
        '/api/v2/flights/search',
        body: body,
        options: _supplierTimeout,
      );

      final list = <FlightOffer>[];
      if (res is Map<String, dynamic> && res['offers'] is List) {
        final offers = res['offers'] as List;
        var unpriced = 0;
        for (var i = 0; i < offers.length; i++) {
          final item = offers[i];
          if (item is Map<String, dynamic>) {
            final f = _parseFlightOffer(item, from, to, i);
            if (f == null) {
              unpriced++;
              continue;
            }
            list.add(f);
            _flightById[f.id] = f;
          }
        }
        if (unpriced > 0) {
          debugPrint('[catalog] $routeKey: skipped $unpriced of ${offers.length} offers with no PHP price');
        }
      }

      if (list.isNotEmpty) {
        list.sort((a, b) => a.price.compareTo(b.price));
        _flightsByRoute[routeKey] = list;
        _offlineKeys.remove(routeKey);

        // Persist to local disk cache
        final prefs = await _getPrefs();
        final raw = jsonEncode(list.map((f) => f.toJson()).toList());
        await prefs.setString('cheapestgo_cache_flights_$routeKey', raw);
        return list;
      }
    } catch (_) {
      // Network failed or API unavailable: fallback to disk cache
    }

    // Attempt loading from SharedPreferences
    final prefs = await _getPrefs();
    final cachedJson = prefs.getString('cheapestgo_cache_flights_$routeKey');
    if (cachedJson != null && cachedJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(cachedJson) as List;
        final cachedFlights = decoded
            .map((e) => FlightOffer.fromJson(e as Map<String, dynamic>))
            .toList();
        _flightsByRoute[routeKey] = cachedFlights;
        for (final f in cachedFlights) {
          _flightById[f.id] = f;
        }
        _offlineKeys.add(routeKey);
        return cachedFlights;
      } catch (_) {}
    }

    // Neither the network nor a saved answer: no flights, rather than invented ones.
    return const [];
  }

  @override
  Future<void> refresh() async {
    final airportCodes = _hotelsByAirport.keys.toList();
    for (final code in airportCodes) {
      await fetchHotels(code);
    }
    final routes = _flightsByRoute.keys.toList();
    for (final r in routes) {
      final parts = r.split('_');
      if (parts.length == 2) {
        await fetchFlights(parts[0], parts[1]);
      }
    }
  }

  /// A room's rate for **one night**, from a search row that prices the whole stay.
  ///
  /// `/hotels/search` prices each `roomTypes` entry for the entire stay — `price`, `gross` and
  /// `rates[].retailRate.total` all agree on that — while the hotel's own `price` is already
  /// per night and `nights` sits beside it on the hotel, **not** on the room. Taking the room's
  /// figure as a nightly rate put a two-night total on the results card under a `/박` label and
  /// made [Hotel.fromRate] twice what any room costs (#74).
  static int _nightlyRate(Map<String, dynamic> room, {required int nights, required int fallback}) {
    final retail = room['retail'] as Map?;
    final nightly = retail?['nightly'] as num?;
    if (nightly != null) return nightly.round();
    final total = (room['price'] as num?)?.toDouble();
    if (total == null) return fallback;
    return (nights > 1 ? total / nights : total).round();
  }

  /// One coordinate, or null when the supplier does not know it.
  ///
  /// Zero is not a place. A hotel whose content has never been geocoded comes back as
  /// `lat: 0, lng: 0`, and read literally that is a point in the Atlantic off West Africa —
  /// so a Seoul search framed its map on a box reaching from Korea to the Gulf of Guinea,
  /// drew an empty ocean, and collapsed every stay into one cluster in the middle of it.
  /// 283 of 317 Seoul stays answered that way the first time this was pointed at the live
  /// supplier; the mock catalogue never produced a zero, which is why it took real data.
  ///
  /// Both axes are tested together, because a genuine zero on one of them exists — the
  /// equator runs through Kenya and Indonesia, the prime meridian through Ghana — and it is
  /// only the pair being zero that means "not known".
  static (double?, double?) _coordinates(Object? lat, Object? lng) {
    final latitude = (lat as num?)?.toDouble();
    final longitude = (lng as num?)?.toDouble();
    if (latitude == null || longitude == null) return (null, null);
    if (latitude == 0 && longitude == 0) return (null, null);
    return (latitude, longitude);
  }

  Hotel _parseHotelFromSearch(Map<String, dynamic> item, Airport airport, {DestinationSuggestion? at}) {
    final hId = item['hotelId']?.toString() ?? item['id']?.toString() ?? 'hotel_${item.hashCode}';
    final name = item['name']?.toString() ?? 'Hotel';
    final city = item['city']?.toString() ?? item['address']?.toString() ?? at?.name ?? airport.city;
    final nested = item['coordinates'] as Map<String, dynamic>?;
    final (lat, lng) = switch (_coordinates(item['lat'], item['lng'])) {
      (final double a, final double b) => (a, b),
      _ => _coordinates(nested?['lat'], nested?['lng']),
    };

    double distance = (item['distanceKm'] as num?)?.toDouble() ?? 2.5;
    if (lat != null && lng != null) {
      distance = MockTravelCatalog.distanceKm(
            (at?.latitude ?? airport.latitude, at?.longitude ?? airport.longitude), (lat, lng));
    }

    final score = (item['reviewRating'] as num?)?.toDouble() ??
        (item['rating'] as num?)?.toDouble() ??
        8.6;
    final reviews = (item['reviews'] as num?)?.toInt() ??
        (item['reviewCount'] as num?)?.toInt() ??
        120;

    final tags = <String>[];
    final amenities = (item['amenities'] as List?)
            ?.map((e) => e.toString().toLowerCase())
            .toList() ??
        const [];
    if (amenities.any((a) => a.contains('shuttle') || a.contains('transfer'))) {
      tags.add(kTagShuttle);
    }
    final refundableTag = item['refundableTag']?.toString();
    if (refundableTag != null && refundableTag.isNotEmpty) {
      tags.add(refundableTag);
    }

    final retail = item['retail'] as Map?;
    final price = (retail?['nightly'] as num? ?? item['price'] as num?)?.round() ?? 0;
    // How many nights the room prices below cover. Stated on the hotel, so it has to be read
    // here and handed down rather than looked for on each room (#74).
    final nights = (item['nights'] as num?)?.toInt() ?? 1;
    final rooms = <Room>[];
    if (item['roomTypes'] is List && (item['roomTypes'] as List).isNotEmpty) {
      final rTypes = item['roomTypes'] as List;
      for (var i = 0; i < rTypes.length; i++) {
        final r = rTypes[i];
        if (r is Map<String, dynamic>) {
          final nightly = _nightlyRate(r, nights: nights, fallback: price);
          if (nightly <= 0) continue;
          rooms.add(Room(
            id: r['offerId']?.toString() ?? r['roomCode']?.toString() ?? '${hId}_r$i',
            name: r['roomName']?.toString() ?? 'Room ${i + 1}',
            meta: r['boardCode']?.toString() ?? 'Room only',
            nightlyRate: nightly,
            cancellation: r['refundable'] == true
                ? (r['refundableTag']?.toString() ?? 'Free cancellation')
                : null,
          ));
        }
      }
    }
    if (rooms.isEmpty) {
      rooms.add(Room(
        id: '${hId}_standard',
        name: 'Standard Room',
        meta: 'Room only',
        nightlyRate: price,
        cancellation: refundableTag,
      ));
    }

    final images = <String>[];
    if (item['images'] is List && (item['images'] as List).isNotEmpty) {
      for (final img in (item['images'] as List)) {
        if (img is String && img.isNotEmpty) images.add(img);
      }
    } else if (item['image'] != null && item['image'].toString().isNotEmpty) {
      images.add(item['image'].toString());
    }

    final starRating = (item['starRating'] as num?)?.toInt();
    final badge = starRating != null && starRating >= 5
        ? '5-star'
        : (item['badge']?.toString());

    return Hotel(
      id: hId,
      airportCode: airport.code,
      name: name,
      area: city,
      distanceKm: distance,
      distanceFrom: airport.terminals.split(',').first.trim(),
      score: score,
      reviews: reviews,
      tags: tags,
      rooms: rooms,
      // The supplier's own, not the one the search asked for: the QA catalog answers in USD
      // whatever `currency` the request carried, and a price is only a price with its symbol.
      currency: (retail?['currency'] ?? item['currency'])?.toString().toUpperCase() ?? catalogCurrency,
      // Only when it arrives: the card prints this and nothing it worked out itself.
      anchorDistanceKm: (item['distanceKm'] as num?)?.toDouble(),
      badge: badge,
      images: images,
      latitude: lat,
      longitude: lng,
      address: item['address']?.toString(),
      description: item['description']?.toString(),
    );
  }

  /// The fare in pesos, or null when the offer carries none.
  ///
  /// Prefers the API's `displayPrice` (converted server-side), then `price` when the
  /// airline already priced it in PHP. Never the airline's figure in another currency:
  /// that would show $117.55 as ₱118.
  static int? _pesoPrice(Map<String, dynamic> offer) {
    int? pick(Object? raw) {
      if (raw is! Map<String, dynamic>) return null;
      if (raw['currency']?.toString().toUpperCase() != 'PHP') return null;
      return ((raw['total'] ?? raw['pricePerAdult']) as num?)?.round();
    }

    return pick(offer['displayPrice']) ?? pick(offer['price']);
  }

  FlightOffer? _parseFlightOffer(Map<String, dynamic> offer, String origin, String dest, int index) {
    final offerId = offer['offerId']?.toString() ?? '$origin-$dest-$index';
    final segments = (offer['segments'] as List?) ?? const [];
    final firstSeg = segments.isNotEmpty ? segments.first as Map<String, dynamic>? : null;
    final lastSeg = segments.isNotEmpty ? segments.last as Map<String, dynamic>? : null;

    // api-v2 sends `airline` as the IATA code ("7C") with the name in
    // `airlineName`; older payloads sent an object {code, name}. Accept both.
    final rawAirline = firstSeg?['airline'];
    final airlineObj = rawAirline is Map<String, dynamic> ? rawAirline : null;
    final airlineCode = airlineObj?['code']?.toString() ??
        (rawAirline is String ? rawAirline : null);
    final airline = firstSeg?['airlineName']?.toString() ??
        airlineObj?['name']?.toString() ??
        airlineCode ??
        'Commercial Flight';
    final flightNo = firstSeg?['flightNumber']?.toString() ??
        '${airlineCode ?? 'CG'} ${200 + index * 15}';

    String departs = '08:00';
    final depTime = (firstSeg?['departure'] as Map<String, dynamic>?)?['time']?.toString();
    if (depTime != null && depTime.contains('T')) {
      final tPart = depTime.split('T')[1];
      departs = tPart.substring(0, 5);
    }

    String? arrivesOverride;
    final arrTime = (lastSeg?['arrival'] as Map<String, dynamic>?)?['time']?.toString();
    if (arrTime != null && arrTime.contains('T')) {
      final tPart = arrTime.split('T')[1];
      arrivesOverride = tPart.substring(0, 5);
    }

    final duration = (offer['totalDuration'] as num?)?.toInt() ?? 120;
    final totalStops = (offer['totalStops'] as num?)?.toInt() ?? 0;
    String? stopover;
    if (totalStops > 0 && segments.length > 1) {
      stopover = firstSeg?['destination']?.toString();
    }

    final baggageObj = offer['baggage'] as Map<String, dynamic>?;
    final checkedBags = (baggageObj?['checkedBags'] as num?)?.toInt() ?? 0;
    final baggage = checkedBags > 0 ? '$checkedBags checked bag (20kg)' : 'Cabin bag only';

    final price = _pesoPrice(offer);
    if (price == null) return null;

    return FlightOffer(
      id: offerId,
      airline: airline,
      flightNo: flightNo,
      origin: firstSeg?['origin']?.toString() ?? origin,
      destination: lastSeg?['destination']?.toString() ?? dest,
      departs: departs,
      durationMinutes: duration,
      stopover: stopover,
      baggage: baggage,
      price: price,
      arrivesOverride: arrivesOverride,
    );
  }
}

/// The Offers api-v2 sends for one room, cheapest first.
///
/// Prices arrive per night with the stay total beside them, so nothing here multiplies a
/// rounded nightly figure back up — that is how a two-night stay came to be billed twice over
/// on the web before api-v2 took the division on itself.
List<Offer> _parseOffers(Map<String, dynamic> room) {
  final rates = room['rates'];
  if (rates is! List) return const [];

  final offers = <Offer>[];
  for (final raw in rates) {
    if (raw is! Map<String, dynamic>) continue;
    final offerId = raw['offerId']?.toString();
    if (offerId == null || offerId.isEmpty) continue;

    final retail = raw['retail'] as Map?;
    final nightly = (retail?['nightly'] as num? ?? raw['price'] as num?)?.round();
    if (nightly == null) continue;

    offers.add(Offer(
      offerId: offerId,
      nightlyRate: nightly,
      stayTotal: (retail?['total'] ?? raw['stayTotal']) as num? ?? nightly,
      includesHotelFee: retail != null,
      currency: (retail?['currency'] ?? raw['currency'])?.toString().toUpperCase() ?? catalogCurrency,
      boardName: raw['boardName']?.toString() ?? raw['boardCode']?.toString() ?? 'Room only',
      refundable: raw['refundable'] == true,
      cancellationDeadline: DateTime.tryParse(raw['cancellationDeadline']?.toString() ?? ''),
      bed: raw['bed']?.toString(),
      terms: (raw['offerTerms'] as List?)?.map((e) => e.toString()).toList() ?? const [],
    ));
  }

  offers.sort((a, b) => a.nightlyRate.compareTo(b.nightlyRate));
  return offers;
}

/// A room's own photographs. Two field names for one thing, as the web reads them.
List<String> _roomPhotos(Map<String, dynamic> room) {
  final gallery = (room['content'] as Map<String, dynamic>?)?['gallery'];
  final photos = gallery is List ? gallery : room['roomPhotos'];
  if (photos is! List) return const [];
  return photos.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
}
