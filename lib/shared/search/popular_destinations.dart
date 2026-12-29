import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/search/destinations_api.dart';

/// The places V2 has a destination page for, and how the hotel search has to be asked for each.
/// The web's list is `src/shared/lib/destinations.ts`.
///
/// The name in a link is not enough. "ho-chi-minh" is the city of Ho Chi Minh City, Palawan and
/// Bali are provinces, the Maldives a country, and Siargao's stays are filed under its towns.
/// Asked by the bare name, those pages came back empty or with another country's stays.
const popularDestinations = <String, DestinationSuggestion>{
    'boracay': DestinationSuggestion(id: 'boracay', kind: DestinationKind.city, name: 'Boracay', countryCode: 'PH'),
    'palawan': DestinationSuggestion(id: 'palawan', kind: DestinationKind.city, name: 'Palawan', countryCode: 'PH', rung: 'province'),
    'siargao': DestinationSuggestion(
        id: 'siargao', kind: DestinationKind.city, name: 'Siargao', countryCode: 'PH',
        latitude: 9.85, longitude: 126.05, startsNearby: true,
    ),
    'cebu': DestinationSuggestion(id: 'cebu', kind: DestinationKind.city, name: 'Cebu', countryCode: 'PH'),
    'manila': DestinationSuggestion(id: 'manila', kind: DestinationKind.city, name: 'Manila', countryCode: 'PH'),
    'bali': DestinationSuggestion(id: 'bali', kind: DestinationKind.city, name: 'Bali', countryCode: 'ID', rung: 'province'),
    'bangkok': DestinationSuggestion(id: 'bangkok', kind: DestinationKind.city, name: 'Bangkok', countryCode: 'TH'),
    'phuket': DestinationSuggestion(id: 'phuket', kind: DestinationKind.city, name: 'Phuket', countryCode: 'TH'),
    'singapore': DestinationSuggestion(id: 'singapore', kind: DestinationKind.city, name: 'Singapore', countryCode: 'SG'),
    'kuala-lumpur': DestinationSuggestion(id: 'kuala-lumpur', kind: DestinationKind.city, name: 'Kuala Lumpur', countryCode: 'MY'),
    'ho-chi-minh': DestinationSuggestion(id: 'ho-chi-minh', kind: DestinationKind.city, name: 'Ho Chi Minh City', countryCode: 'VN'),
    'da-nang': DestinationSuggestion(id: 'da-nang', kind: DestinationKind.city, name: 'Da Nang', countryCode: 'VN'),
    'tokyo': DestinationSuggestion(id: 'tokyo', kind: DestinationKind.city, name: 'Tokyo', countryCode: 'JP'),
    'osaka': DestinationSuggestion(id: 'osaka', kind: DestinationKind.city, name: 'Osaka', countryCode: 'JP'),
    'seoul': DestinationSuggestion(id: 'seoul', kind: DestinationKind.city, name: 'Seoul', countryCode: 'KR'),
    'hong-kong': DestinationSuggestion(id: 'hong-kong', kind: DestinationKind.city, name: 'Hong Kong', countryCode: 'HK'),
    'taipei': DestinationSuggestion(id: 'taipei', kind: DestinationKind.city, name: 'Taipei', countryCode: 'TW'),
    'maldives': DestinationSuggestion(id: 'maldives', kind: DestinationKind.country, name: 'Maldives', countryCode: 'MV'),
    'sydney': DestinationSuggestion(id: 'sydney', kind: DestinationKind.city, name: 'Sydney', countryCode: 'AU'),
    'melbourne': DestinationSuggestion(id: 'melbourne', kind: DestinationKind.city, name: 'Melbourne', countryCode: 'AU'),
};

/// "da-lat" → "Da Lat", for a page that is not one of [popularDestinations].
String destinationFromSlug(String slug) => slug
    .split('-')
    .where((w) => w.isNotEmpty)
    .map((w) => w[0].toUpperCase() + w.substring(1))
    .join(' ');

/// The place a destination page searches, or null when the link names none.
DestinationSuggestion? destinationForSlug(String slug) {
    final known = popularDestinations[slug.toLowerCase()];
    if (known != null) return known;
    final name = destinationFromSlug(slug);
    return name.isEmpty ? null : DestinationSuggestion(id: name, kind: DestinationKind.city, name: name);
}

/// What the place is called in the language being shown: 보라카이, ボラカイ, 长滩岛. The search
/// still asks for it by its English name, which is what the hotel suppliers know.
String destinationLabel(AppLocalizations t, DestinationSuggestion place) => switch (place.id) {
    'boracay' => t.destinationNames_boracay,
    'palawan' => t.destinationNames_palawan,
    'siargao' => t.destinationNames_siargao,
    'cebu' => t.destinationNames_cebu,
    'manila' => t.destinationNames_manila,
    'bali' => t.destinationNames_bali,
    'bangkok' => t.destinationNames_bangkok,
    'phuket' => t.destinationNames_phuket,
    'singapore' => t.destinationNames_singapore,
    'kuala-lumpur' => t.destinationNames_kuala_lumpur,
    'ho-chi-minh' => t.destinationNames_ho_chi_minh,
    'da-nang' => t.destinationNames_da_nang,
    'tokyo' => t.destinationNames_tokyo,
    'osaka' => t.destinationNames_osaka,
    'seoul' => t.destinationNames_seoul,
    'hong-kong' => t.destinationNames_hong_kong,
    'taipei' => t.destinationNames_taipei,
    'maldives' => t.destinationNames_maldives,
    'sydney' => t.destinationNames_sydney,
    'melbourne' => t.destinationNames_melbourne,
    _ => place.name,
};

/// The stay to search when a link names none: the next Friday to Sunday, as V2 quotes it.
///
/// Never today or tomorrow, which the hotel suppliers have almost nothing for. On a Thursday or
/// a Friday that means the Friday of the week after.
(DateTime checkIn, DateTime checkOut) defaultStay([DateTime? today]) {
    final now = today ?? DateTime.now();
    var days = (DateTime.friday - now.weekday + 7) % 7;
    if (days < 2) days += 7;
    return (
        DateTime(now.year, now.month, now.day + days),
        DateTime(now.year, now.month, now.day + days + 2),
    );
}
