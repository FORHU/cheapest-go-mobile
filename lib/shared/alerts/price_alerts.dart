/// A traveller's price alerts: a route they want to hear about when its fare drops.
///
/// In `shared/` because two features need it — the button sits on flight results and the list
/// sits in the account — and a feature may not reach into another.
///
/// Read against api-v2's own fields (`routes/price-alerts.route.ts`): `origin`, `destination`,
/// `cabin_class`, `adults`, `target_price`, `current_price`, `is_active`. V2's account list
/// reads `title` and `threshold_price`, which api-v2 does not send; this follows the API.
library;

import 'package:cheapest_go_mobile/shared/lib/http.dart';

class PriceAlert {
    const PriceAlert({
        required this.id,
        required this.origin,
        required this.destination,
        required this.cabinClass,
        required this.adults,
        required this.active,
        this.targetPrice,
        this.currentPrice,
        this.createdAt,
        this.currency = 'USD',
    });

    final String id;
    final String origin;
    final String destination;
    final String cabinClass;
    final int adults;
    final bool active;
    final num? targetPrice;
    final num? currentPrice;
    final DateTime? createdAt;

    /// What [targetPrice] and [currentPrice] are in.
    final String currency;

    factory PriceAlert.fromJson(Map json) {
        num? number(Object? v) => v is num ? v : num.tryParse(v?.toString() ?? '');
        return PriceAlert(
            id: (json['id'] ?? '').toString(),
            origin: (json['origin'] ?? '').toString().toUpperCase(),
            destination: (json['destination'] ?? '').toString().toUpperCase(),
            cabinClass: (json['cabin_class'] ?? 'economy').toString(),
            adults: number(json['adults'])?.toInt() ?? 1,
            active: json['is_active'] != false,
            targetPrice: number(json['target_price']),
            currentPrice: number(json['current_price']),
            createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
            currency: (json['currency'] ?? 'USD').toString().toUpperCase(),
        );
    }

    /// Whether this alert watches the route a search is showing, as V2's button decides it.
    bool watches({required String origin, required String destination, required int adults, required String cabin}) =>
        active &&
        this.origin == origin.toUpperCase() &&
        this.destination == destination.toUpperCase() &&
        this.adults == adults &&
        cabinClass == cabin;
}

class PriceAlertsApi {
    PriceAlertsApi({HttpClientAdapter? client}) : _client = client ?? HttpClientAdapter();

    final HttpClientAdapter _client;

    static const _signedIn = HttpRequestOptions(useMobileApiKey: true, requiresAuth: true);

    Future<List<PriceAlert>> list() async {
        final res = await _client.get('/api/v2/price-alerts', options: _signedIn);
        final rows = res is Map ? res['data'] : res;
        return [
            for (final row in (rows is List ? rows : const []))
                if (row is Map) PriceAlert.fromJson(row),
        ];
    }

    /// api-v2 wants three-letter airport codes, a cabin it knows and 1 to 9 adults, and holds at
    /// most 10 active alerts per account — a refusal is an `ApiError` for the caller to say.
    Future<PriceAlert> create({
        required String origin,
        required String destination,
        required String cabin,
        required int adults,
    }) async {
        final res = await _client.post(
            '/api/v2/price-alerts',
            body: {
                'origin': origin.toUpperCase(),
                'destination': destination.toUpperCase(),
                'cabin_class': cabin,
                'adults': adults,
            },
            options: _signedIn,
        );
        final data = res is Map ? res['data'] : null;
        return PriceAlert.fromJson(data is Map ? data : const {});
    }

    Future<void> delete(String id) =>
        _client.delete('/api/v2/price-alerts/${Uri.encodeComponent(id)}', options: _signedIn);
}

/// The app's instance. Replaced in tests.
PriceAlertsApi priceAlertsApi = PriceAlertsApi();
