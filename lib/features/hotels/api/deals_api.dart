import 'package:cheapest_go_mobile/shared/lib/http.dart';

/// A promoted stay from api-v2's `hotel_deals` table, as `GET /api/v2/hotels/deals` returns the
/// rows. Read in the table's own column names.
class HotelDeal {
    const HotelDeal({
        required this.hotelCode,
        required this.name,
        required this.location,
        required this.price,
        required this.currency,
        this.originalPrice,
        this.stars,
        this.rating,
        this.imageUrl,
        this.discountTag,
        this.discountPct,
        this.checkIn,
        this.checkOut,
    });

    /// What `/hotel/:id` takes. A row without one is not listed: it has nowhere to open.
    final String hotelCode;
    final String name;
    final String location;
    final num price;
    final String currency;
    final num? originalPrice;
    final int? stars;
    final double? rating;
    final String? imageUrl;
    final String? discountTag;
    final int? discountPct;

    /// The dates the price was found for.
    final DateTime? checkIn;
    final DateTime? checkOut;

    static HotelDeal? fromJson(Map json) {
        num? number(Object? v) => v is num ? v : num.tryParse(v?.toString() ?? '');
        String? text(Object? v) {
            final s = v?.toString().trim();
            return s == null || s.isEmpty ? null : s;
        }

        final code = text(json['hotel_code']);
        final name = text(json['name']);
        final price = number(json['price']);
        // A row priced at 0 would advertise a free hotel: the column defaults to it.
        if (code == null || name == null || price == null || price <= 0) return null;
        return HotelDeal(
            hotelCode: code,
            name: name,
            location: text(json['location']) ?? text(json['destination']) ?? '',
            price: price,
            currency: (text(json['currency']) ?? 'PHP').toUpperCase(),
            originalPrice: switch (number(json['original_price'])) { final p? when p > price => p, _ => null },
            stars: switch (number(json['stars'])) { final s? when s > 0 => s.toInt(), _ => null },
            rating: switch (number(json['rating'])) { final r? when r > 0 => r.toDouble(), _ => null },
            imageUrl: switch (text(json['image_url'])) { final u? when u.startsWith('https://') => u, _ => null },
            discountTag: text(json['discount_tag']),
            discountPct: switch (number(json['discount_pct'])) { final p? when p > 0 => p.toInt(), _ => null },
            checkIn: DateTime.tryParse(text(json['check_in']) ?? ''),
            checkOut: DateTime.tryParse(text(json['check_out']) ?? ''),
        );
    }
}

class DealsApi {
    DealsApi({HttpClientAdapter? client}) : _client = client ?? HttpClientAdapter();

    final HttpClientAdapter _client;

    static const _options = HttpRequestOptions(useMobileApiKey: true, requiresAuth: false);

    /// Up to [limit] deals, newest first, as V2's deals page asks for them (24).
    Future<List<HotelDeal>> list({int limit = 24}) async {
        final res = await _client.get('/api/v2/hotels/deals?limit=$limit', options: _options);
        final rows = res is Map ? (res['deals'] ?? res['hotels'] ?? res['data']) : res;
        return [
            for (final row in (rows is List ? rows : const []))
                if (row is Map) ?HotelDeal.fromJson(row),
        ];
    }
}

/// The app's instance. Replaced in tests.
DealsApi dealsApi = DealsApi();
