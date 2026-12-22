import 'package:cheapest_go_mobile/shared/lib/http.dart';

/// The promoted price for a city, as V2's landing tiles read it (`featured.api.ts`).
///
/// `GET /api/v2/hotels/featured?city=&cc=` reads two of api-v2's own tables and never reaches
/// a supplier, which is why it is safe to ask on every visit to the home screen. The price is
/// one an admin chose to promote, not a quote for the traveller's dates, so it is shown as
/// "from …" and never booked.
class FeaturedStaysApi {
    FeaturedStaysApi({HttpClientAdapter? client}) : _client = client ?? HttpClientAdapter();

    final HttpClientAdapter _client;

    static const _options = HttpRequestOptions(useMobileApiKey: true, requiresAuth: false);

    /// The promoted nightly price in [city], or null when there is none or it could not be
    /// read. A tile without a price is what the screen showed before, so every failure is
    /// "no price" rather than an error.
    Future<({num price, String currency})?> fromPrice(String city, String countryCode) async {
        try {
            final query = Uri(queryParameters: {'city': city, 'cc': countryCode}).query;
            final res = await _client.get('/api/v2/hotels/featured?$query', options: _options);
            final stay = res is Map ? res['stay'] : null;
            if (stay is! Map) return null;
            final raw = stay['price'];
            final price = raw is num ? raw : num.tryParse(raw?.toString() ?? '');
            // A stay with no price would advertise nothing, as V2 also decides.
            if ((stay['name'] ?? '').toString().isEmpty || price == null || price <= 0) return null;
            return (price: price, currency: (stay['currency'] ?? 'USD').toString().toUpperCase());
        } catch (_) {
            return null;
        }
    }
}

/// The app's instance. Replaced in tests.
FeaturedStaysApi featuredStaysApi = FeaturedStaysApi();
