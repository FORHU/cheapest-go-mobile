/// Grokbot's picks for a trip: `POST /api/v2/recommendations`, as V2's
/// `features/recommendations/api/recommendations.api.ts` reads it.
///
/// In `shared/` because three features show the strip — hotel results, the property page and
/// flight results — and a feature may not reach into another.
library;

import 'dart:convert';

import 'package:cheapest_go_mobile/shared/lib/http.dart';

enum PickKind { hotel, flight, activity, esim, insurance, transfer, airportService }

PickKind? _kind(Object? raw) => switch (raw) {
    'hotel' => PickKind.hotel,
    'flight' => PickKind.flight,
    'activity' => PickKind.activity,
    'esim' => PickKind.esim,
    'insurance' => PickKind.insurance,
    'transfer' => PickKind.transfer,
    'airport_service' => PickKind.airportService,
    _ => null,
};

/// Where a pick leads: one of our stays, one of the fares on the page, or a partner's page.
sealed class PickTarget {
    const PickTarget();
}

class HotelTarget extends PickTarget {
    const HotelTarget(this.hotelId);
    final String hotelId;
}

class FlightTarget extends PickTarget {
    const FlightTarget(this.offerId);
    final String offerId;
}

class ExternalTarget extends PickTarget {
    const ExternalTarget(this.url);
    final Uri url;
}

class RecommendedPick {
    const RecommendedPick({
        required this.kind,
        required this.partner,
        required this.title,
        required this.target,
        required this.sponsored,
        this.brand,
        this.reason,
        this.price,
        this.dealEndsOn,
        this.dealCode,
        this.dealTerms,
    });

    final PickKind kind;

    /// A partner's pick rather than one of ours.
    final bool partner;
    final String title;
    final String? brand;

    /// Grok's one line, in the trip's language. Absent from the fallback ranker.
    final String? reason;
    final ({num amount, String currency, String basis})? price;
    final PickTarget target;

    /// Every partner pick: the card carries the Sponsored badge and the strip the disclosure.
    final bool sponsored;
    final String? dealEndsOn;
    final String? dealCode;
    final String? dealTerms;

    /// Null for anything the app cannot show safely: an unknown kind or target, or a partner
    /// link that is not https.
    static RecommendedPick? fromJson(Map json) {
        final kind = _kind(json['kind']);
        final title = json['title']?.toString().trim() ?? '';
        final target = json['target'];
        if (kind == null || title.isEmpty || target is! Map) return null;

        final PickTarget? to = switch (target['type']) {
            'hotel' when '${target['hotelId'] ?? ''}'.isNotEmpty => HotelTarget('${target['hotelId']}'),
            'flight_offer' when '${target['offerId'] ?? ''}'.isNotEmpty => FlightTarget('${target['offerId']}'),
            'external' => switch (Uri.tryParse('${target['url'] ?? ''}')) {
                final url? when url.scheme == 'https' && url.host.isNotEmpty => ExternalTarget(url),
                _ => null,
            },
            _ => null,
        };
        if (to == null) return null;

        final price = json['price'];
        final amount = price is Map ? price['amount'] : null;
        final deal = json['deal'];
        String? text(Object? v) {
            final s = v?.toString().trim();
            return s == null || s.isEmpty ? null : s;
        }

        return RecommendedPick(
            kind: kind,
            partner: json['source'] == 'partner',
            title: title,
            brand: text(json['brand']),
            reason: text(json['reason']),
            price: price is Map && amount is num && amount > 0
                ? (
                    amount: amount,
                    currency: '${price['currency'] ?? 'USD'}'.toUpperCase(),
                    basis: '${price['basis'] ?? 'total'}',
                )
                : null,
            target: to,
            sponsored: json['sponsored'] == true,
            dealEndsOn: deal is Map ? text(deal['endsOn']) : null,
            dealCode: deal is Map ? text(deal['code']) : null,
            dealTerms: deal is Map ? text(deal['terms']) : null,
        );
    }
}

class RecommendationsApi {
    RecommendationsApi({HttpClientAdapter? client, DateTime Function()? now})
        : _client = client ?? HttpClientAdapter(),
          _now = now ?? DateTime.now;

    final HttpClientAdapter _client;
    final DateTime Function() _now;

    static const _options = HttpRequestOptions(useMobileApiKey: true, requiresAuth: false);

    /// api-v2 caches a Grok answer for ten minutes, so asking again sooner gets the same picks.
    static const fresh = Duration(minutes: 10);

    final _cache = <String, ({DateTime at, List<RecommendedPick> picks})>{};

    /// The picks for [request], or none. The strip is an extra beside the page's own results,
    /// so a failure, a rate limit or the recommender being off all read as "no picks".
    Future<List<RecommendedPick>> fetch(Map<String, dynamic> request) async {
        final key = jsonEncode(request);
        final cached = _cache[key];
        if (cached != null && _now().difference(cached.at) < fresh) return cached.picks;
        try {
            final res = await _client.post('/api/v2/recommendations', body: request, options: _options);
            final rows = res is Map ? res['picks'] : null;
            final picks = [
                for (final row in (rows is List ? rows : const []))
                    if (row is Map) ?RecommendedPick.fromJson(row),
            ];
            _cache[key] = (at: _now(), picks: picks);
            return picks;
        } catch (_) {
            return const [];
        }
    }
}

/// The app's instance. Replaced in tests.
RecommendationsApi recommendationsApi = RecommendationsApi();
