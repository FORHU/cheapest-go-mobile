import 'package:cheapest_go_mobile/shared/lib/env.dart';
import 'package:cheapest_go_mobile/shared/lib/http.dart';

/// Airport lounges, sold by LoungePair and answered by api-v2 (`POST /referrals/lounges`). The web's
/// half is `src/features/referrals`. Nothing is bought here: a pass is booked and paid on LoungePair.

/// What LoungePair sells at an airport, in the order the pages show them.
enum LoungeKind { lounge, spa, sleep, dining, activity }

/// The only kind of flight whose travellers can reach an offer.
enum LoungeServes { international, domestic }

class Lounge {
    const Lounge({
        required this.id,
        required this.name,
        required this.url,
        this.kind = LoungeKind.lounge,
        this.terminal,
        this.location,
        this.image,
        this.price,
        this.serves,
    });

    final String id;
    final String name;
    final LoungeKind kind;
    final String? terminal;

    /// LoungePair's words for where it is: "Airside (after security) · International Departures".
    final String? location;
    final String? image;

    /// The "from" price for one adult, in LoungePair's currency.
    final ({num amount, String currency})? price;

    /// Null for either kind of flight, or not known.
    final LoungeServes? serves;

    /// The offer's own page on LoungePair, without the brand's tag.
    final String url;

    static Lounge? tryParse(Object? json) {
        if (json is! Map) return null;
        final id = json['id']?.toString() ?? '';
        final name = json['name']?.toString() ?? '';
        final url = json['url']?.toString() ?? '';
        final kind = LoungeKind.values.asNameMap()[json['kind']?.toString()];
        if (id.isEmpty || name.isEmpty || url.isEmpty || kind == null) return null;
        final image = json['image']?.toString();
        return Lounge(
            id: id,
            name: name,
            url: url,
            kind: kind,
            terminal: json['terminal']?.toString(),
            location: json['location']?.toString(),
            image: image != null && image.startsWith('https://') ? image : null,
            price: switch (json['price']) {
                {'amount': final num amount, 'currency': final String currency} => (amount: amount, currency: currency),
                _ => null,
            },
            serves: LoungeServes.values.asNameMap()[json['serves']?.toString()],
        );
    }
}

class AirportLounges {
    const AirportLounges({required this.airport, required this.lounges, this.city});

    final String airport;
    final String? city;

    /// Cheapest first, unpriced last, every kind together.
    final List<Lounge> lounges;

    /// "Seoul (ICN)", or the code of an airport api-v2 has no city for.
    String get label => city == null || city!.isEmpty ? airport : '$city ($airport)';

    static AirportLounges? tryParse(Object? json) {
        if (json is! Map || json['airport'] == null) return null;
        return AirportLounges(
            airport: json['airport'].toString(),
            city: json['city']?.toString(),
            lounges: [
                for (final raw in json['lounges'] is List ? json['lounges'] as List : const [])
                    ?Lounge.tryParse(raw),
            ],
        );
    }
}

/// What is asked: where a trip leaves from, or where it lands.
class LoungesAsked {
    const LoungesAsked(this.airports, {this.landing = false, this.origin, this.destination});

    final List<String> airports;

    /// Just landed there, rather than flying out of it.
    final bool landing;

    /// The flight's two ends. With them api-v2 leaves out the lounges only the other kind of flight
    /// can reach.
    final String? origin;
    final String? destination;

    String get key => '${landing ? 'in' : 'out'}:${airports.join(',')}:${origin ?? ''}-${destination ?? ''}';
}

class LoungesApi {
    LoungesApi({this.client, this.now = DateTime.now});

    /// Null for the app's own; given in tests.
    final HttpClientAdapter? client;
    final DateTime Function() now;

    /// How long an answer is shown. LoungePair lets a price be kept 15 minutes in all, and api-v2
    /// may already have had it for ten.
    static const keep = Duration(minutes: 4);

    final _answers = <String, (DateTime, Future<List<AirportLounges>?>)>{};

    /// The airports with something to show, in the order asked; null when it could not be found out.
    /// Never an error the traveller sees: lounges are an extra, and are simply not drawn.
    Future<List<AirportLounges>?> at(LoungesAsked asked, {bool again = false}) {
        if (asked.airports.isEmpty) return Future.value(const []);
        final held = _answers[asked.key];
        if (!again && held != null && now().difference(held.$1) < keep) return held.$2;
        final answer = _ask(asked);
        _answers[asked.key] = (now(), answer);
        return answer;
    }

    Future<List<AirportLounges>?> _ask(LoungesAsked asked) async {
        // A build on the compiled-in catalogue has no server to ask.
        if (client == null && kCatalogMode == 'mock') return null;
        try {
            final res = await (client ?? HttpClientAdapter()).post(
                '/api/v2/referrals/lounges',
                body: {
                    'airports': asked.airports,
                    if (asked.landing) 'arrivals': asked.airports,
                    if (asked.origin != null && asked.destination != null)
                        'route': {'origin': asked.origin, 'destination': asked.destination},
                },
                options: const HttpRequestOptions(
                    useMobileApiKey: true,
                    requiresAuth: false,
                    timeout: Duration(seconds: 10),
                ),
            );
            final list = res is Map ? res[asked.landing ? 'arrivals' : 'airports'] : null;
            if (list is! List) return null;
            return [
                for (final raw in list)
                    if (AirportLounges.tryParse(raw) case final a? when a.lounges.isNotEmpty) a,
            ];
        } catch (_) {
            // Not held on to: the next screen that wants them asks again.
            _answers.remove(asked.key);
            return null;
        }
    }
}

/// The app's instance. Replaced in tests.
LoungesApi loungesApi = LoungesApi();
