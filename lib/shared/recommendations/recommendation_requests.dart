/// The bodies the pages send to `POST /api/v2/recommendations`, as V2's `lib/build-request.ts`
/// builds them.
///
/// api-v2 refuses the whole request (422) if one field is off, so these keep to its limits:
/// names cut to 60 characters, at most ten own results, only well-formed dates and codes. A
/// page that cannot name a destination gets null and asks nothing.
library;

final _day = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final _iata = RegExp(r'^[A-Z]{3}$');
final _country = RegExp(r'^[A-Z]{2}$');
const _locales = {'en', 'ko', 'ja', 'zh'};
const _maxOwn = 10;
const _searchLimit = 6;
const _propertyLimit = 4;

/// On a hotel's own page: what else the trip needs, never another hotel.
const _propertyWants = ['flight', 'activity', 'esim', 'insurance', 'transfer', 'airport_service'];

String? _short(String? s) {
    var v = (s ?? '').trim();
    if (v.length > 60) v = v.substring(0, 60).trim();
    return v.isEmpty ? null : v;
}

String? _code(String? s, RegExp re) {
    final v = (s ?? '').trim().toUpperCase();
    return re.hasMatch(v) ? v : null;
}

String? _dayOf(DateTime? d) {
    if (d == null) return null;
    final s = '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    return _day.hasMatch(s) ? s : null;
}

int _clamp(int n, int min, int max) => n < min ? min : (n > max ? max : n);

Map<String, dynamic>? _party({required int adults, required int children, required String currency, required String locale}) {
    final code = _code(currency, _iata);
    if (code == null) return null;
    return {
        'adults': _clamp(adults, 1, 9),
        'children': _clamp(children, 0, 8),
        'currency': code,
        'locale': _locales.contains(locale) ? locale : 'en',
    };
}

/// A stay's dates, only as a pair the API accepts: check-out after check-in.
Map<String, String> _stay(DateTime? checkIn, DateTime? checkOut) {
    final a = _dayOf(checkIn);
    final b = _dayOf(checkOut);
    return a != null && b != null && b.compareTo(a) > 0 ? {'checkIn': a, 'checkOut': b} : const {};
}

/// A stay as the results list shows it, its price already in the display currency.
typedef ListedStay = ({String id, String name, num price, String currency, double? stars, double? rating, String? area});

/// The hotel search page's request. The cheapest ten priced stays, by price then id, so
/// re-sorting the list builds an equal body and asks nothing new.
Map<String, dynamic>? hotelSearchRequest({
    required String destination,
    String? countryCode,
    DateTime? checkIn,
    DateTime? checkOut,
    required int adults,
    int children = 0,
    required String currency,
    required String locale,
    required List<ListedStay> stays,
}) {
    final city = _short(destination);
    final who = _party(adults: adults, children: children, currency: currency, locale: locale);
    if (city == null || who == null) return null;
    final cc = _code(countryCode, _country);

    final own = stays
        .where((h) => h.price > 0 && h.currency.toUpperCase() == who['currency'] && _short(h.id) == h.id && h.name.trim().isNotEmpty)
        .toList()
      ..sort((a, b) {
          final byPrice = a.price.compareTo(b.price);
          return byPrice != 0 ? byPrice : a.id.compareTo(b.id);
      });

    final hotels = [
        for (final h in own.take(_maxOwn))
            {
                'id': h.id,
                'name': h.name.trim().length > 120 ? h.name.trim().substring(0, 120) : h.name.trim(),
                'nightlyRate': h.price,
                if (h.stars != null && h.stars! >= 0 && h.stars! <= 5) 'stars': h.stars,
                if (h.rating != null && h.rating! >= 0 && h.rating! <= 10) 'rating': h.rating,
                'area': ?_short(h.area),
            },
    ];

    return {
        'surface': 'hotel_search',
        'trip': {
            'destination': {'city': city, 'countryCode': ?cc},
            ..._stay(checkIn, checkOut),
            ...who,
        },
        if (hotels.isNotEmpty) 'ownResults': {'hotels': hotels},
        'limit': _searchLimit,
    };
}

/// A fare as the results list shows it, its total already in the display currency.
typedef ListedFare = ({String offerId, String carrier, num total, int stops, int durationMinutes, String departAt});

/// The flight search page's request.
Map<String, dynamic>? flightSearchRequest({
    required String destinationCity,
    String? destinationIata,
    String? originIata,
    DateTime? departDate,
    DateTime? returnDate,
    required int adults,
    int children = 0,
    required String currency,
    required String locale,
    required List<ListedFare> fares,
}) {
    final city = _short(destinationCity);
    final who = _party(adults: adults, children: children, currency: currency, locale: locale);
    if (city == null || who == null) return null;
    final to = _code(destinationIata, _iata);
    final from = _code(originIata, _iata);
    final depart = _dayOf(departDate);
    final asked = _dayOf(returnDate);
    final back = depart != null && asked != null && asked.compareTo(depart) >= 0 ? asked : null;

    final own = fares
        .where((f) => f.total > 0 && _short(f.offerId) == f.offerId && f.durationMinutes > 0 &&
            _short(f.carrier) != null && _short(f.departAt) != null)
        .toList()
      ..sort((a, b) {
          final byPrice = a.total.compareTo(b.total);
          return byPrice != 0 ? byPrice : a.offerId.compareTo(b.offerId);
      });

    final flights = [
        for (final f in own.take(_maxOwn))
            {
                'offerId': f.offerId,
                'carrier': _short(f.carrier),
                'total': f.total,
                'stops': _clamp(f.stops, 0, 5),
                'durationMinutes': f.durationMinutes,
                'departAt': _short(f.departAt),
            },
    ];

    return {
        'surface': 'flight_search',
        'trip': {
            'destination': {'city': city, 'iata': ?to},
            if (from != null) 'origin': {'iata': from},
            'departDate': ?depart,
            'returnDate': ?back,
            // A round trip is also a stay: its dates let a partner hotel search open on them.
            if (back != null) ..._stay(departDate, returnDate),
            ...who,
        },
        if (flights.isNotEmpty) 'ownResults': {'flights': flights},
        'limit': _searchLimit,
    };
}

/// The property page's request: what else the trip needs, a flight there included.
Map<String, dynamic>? propertyRequest({
    required String? city,
    String? countryCode,
    DateTime? checkIn,
    DateTime? checkOut,
    required int adults,
    int children = 0,
    required String currency,
    required String locale,
}) {
    final place = _short(city);
    final who = _party(adults: adults, children: children, currency: currency, locale: locale);
    if (place == null || who == null) return null;
    final cc = _code(countryCode, _country);
    return {
        'surface': 'property',
        'trip': {
            'destination': {'city': place, 'countryCode': ?cc},
            ..._stay(checkIn, checkOut),
            ...who,
        },
        'want': _propertyWants,
        'limit': _propertyLimit,
    };
}
