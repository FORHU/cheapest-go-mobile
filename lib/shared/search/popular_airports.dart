/// Where a flight search starts before anything is typed: V2's `POPULAR_AIRPORTS`
/// (`features/search/lib/popular-airports.ts`), Manila first, in V2's order.
///
/// And the airport a flight leaves from by default, which V2 chooses by the page's language:
/// Seoul for Korean, Tokyo for Japanese, Manila otherwise.
library;

import 'package:cheapest_go_mobile/shared/search/destinations_api.dart';

DestinationSuggestion _airport(String code, String city, String name, String countryCode) =>
    DestinationSuggestion(
        id: code,
        kind: DestinationKind.airport,
        name: name,
        city: city,
        countryCode: countryCode,
        iata: code,
    );

final List<DestinationSuggestion> kPopularAirports = [
    _airport('MNL', 'Manila', 'Ninoy Aquino International Airport', 'PH'),
    _airport('ICN', 'Seoul', 'Incheon International Airport', 'KR'),
    _airport('NRT', 'Tokyo', 'Narita International Airport', 'JP'),
    _airport('KIX', 'Osaka', 'Kansai International Airport', 'JP'),
    _airport('SIN', 'Singapore', 'Singapore Changi Airport', 'SG'),
    _airport('BKK', 'Bangkok', 'Suvarnabhumi Airport', 'TH'),
    _airport('HKG', 'Hong Kong', 'Hong Kong International Airport', 'HK'),
    _airport('DPS', 'Bali', 'Ngurah Rai International Airport', 'ID'),
];

const _homeAirport = {'ko': 'ICN', 'ja': 'NRT'};

/// V2's `homeAirport(locale)`.
DestinationSuggestion homeAirportFor(String languageCode) {
    final code = _homeAirport[languageCode] ?? 'MNL';
    return kPopularAirports.firstWhere((a) => a.iata == code);
}
