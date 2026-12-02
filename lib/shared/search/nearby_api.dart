import 'package:cheapest_go_mobile/shared/lib/http.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';

/// What is around a property. See #40 and V2's nearby explorer.
///
/// api-v2 asks Google Places and hands back GeoJSON features, so the categories and the
/// radius are its decisions, not this app's: `all`, `restaurant`, `cafe`, `attraction`,
/// `grocery` and the rest map to lists of Google types on that side of the wire.

/// One place near the hotel.
class NearbyPlace {
    const NearbyPlace({
        required this.id,
        required this.name,
        required this.category,
        required this.latitude,
        required this.longitude,
        this.vicinity,
        this.rating,
        this.ratingCount,
        this.photoReference,
        this.photoCredit,
        this.mapsUri,
    });

    /// Google's `place_id`, which the details endpoint is keyed by.
    final String id;
    final String name;

    /// The first of Google's types — "restaurant", "museum" — as api-v2 passes it through.
    final String category;
    final double latitude;
    final double longitude;

    /// The street or district Google names, not a full address.
    final String? vicinity;
    final double? rating;
    final int? ratingCount;

    /// Fetched through api-v2's own proxy rather than Google directly: the key stays server
    /// side, which is the reason the proxy exists. Turn it into something an `Image` can load
    /// with [photoUri] — a reference is not a URL, and Google will not serve one without the
    /// key this app does not have.
    final String? photoReference;

    /// Where the photo for this place lives, or null when there is nothing to show.
    ///
    /// The same address V2 builds, because it is the same proxy: `/api/v2/photos/poi`
    /// exchanges the reference for the image using the server's key. The name and the
    /// coordinates go along with it so the proxy can still find a photo for a place whose
    /// reference has expired — Google's are not permanent.
    ///
    /// This existed on the wire and in this model from the start, and nothing ever called it:
    /// the card drew a category icon in the photo's place, on every result, which read as a
    /// design rather than as a gap.
    /// Who took the photo, as a plain name.
    ///
    /// Google sends the credit as a fragment of HTML — `<a href="…">Ana</a>` — because its
    /// own clients drop it into a web page. Nothing here renders HTML, so the name is lifted
    /// out when the feature is parsed and the markup is left behind.
    final String? photoCredit;

    /// The place on Google Maps. Required beside the photo: a viewer must be able to reach
    /// the original, not merely be told whose it is.
    final String? mapsUri;

    /// The author's name out of Google's `html_attributions` entry.
    ///
    /// Deliberately small. The entry is one anchor written by Google rather than arbitrary
    /// markup from a stranger, the result is shown as text and never as HTML, and anything
    /// unexpected yields null and costs the card its credit — which is the safe direction,
    /// because a card with no credit is one this app must not show a photo on.
    static String? creditFrom(Object? attributions) {
        if (attributions is! List || attributions.isEmpty) return null;
        final first = attributions.first;
        if (first is! String) return null;
        final match = RegExp(r'>([^<]+)<').firstMatch(first);
        final name = match?.group(1)?.trim();
        if (name != null && name.isNotEmpty) return name;
        // No anchor at all: Google occasionally sends a bare name.
        final bare = first.replaceAll(RegExp(r'<[^>]*>'), '').trim();
        return bare.isEmpty ? null : bare;
    }

    Uri? photoUri(String apiUrl) {
        final reference = photoReference;
        if (reference == null || reference.isEmpty) return null;
        // No credit, no photo. Google requires the author to be named wherever one of its
        // photos is shown, so the two travel together or neither is used — enforced here
        // rather than in the card, because a second card somewhere else would forget.
        if (photoCredit == null) return null;
        return Uri.parse(apiUrl).replace(
            path: '/api/v2/photos/poi',
            queryParameters: {
                'name': name,
                'lat': latitude.toString(),
                'lng': longitude.toString(),
                'placeId': id,
                'category': category,
                'photo_reference': reference,
            },
        );
    }

    static NearbyPlace? fromFeature(Map<String, dynamic> feature) {
        final props = feature['properties'];
        final geometry = feature['geometry'];
        if (props is! Map<String, dynamic> || geometry is! Map<String, dynamic>) return null;

        final coordinates = geometry['coordinates'];
        if (coordinates is! List || coordinates.length < 2) return null;

        final id = props['place_id']?.toString();
        final name = props['name']?.toString();
        if (id == null || id.isEmpty || name == null || name.isEmpty) return null;

        return NearbyPlace(
            id: id,
            name: name,
            category: props['category']?.toString() ?? 'all',
            // GeoJSON is longitude first, which is the opposite of every other coordinate in
            // this app and the reason this parsing is in one place.
            longitude: (coordinates[0] as num).toDouble(),
            latitude: (coordinates[1] as num).toDouble(),
            vicinity: props['vicinity']?.toString(),
            rating: (props['rating'] as num?)?.toDouble(),
            ratingCount: (props['userRatingsTotal'] as num?)?.toInt(),
            photoReference: props['photoReference']?.toString(),
            photoCredit: creditFrom(props['photoAttributions']),
            mapsUri: props['mapsUri']?.toString(),
        );
    }
}

/// The categories V2 offers, in V2's order. `all` is what the explorer opens on.
/// V2's `POI_FILTERS`, in V2's order and with its ids — api-v2 maps each to a list of Google
/// types, so the id is a contract rather than a label.
enum NearbyCategory {
    all('all', 'All'),
    restaurant('restaurant', 'Food'),
    cafe('cafe', 'Cafés'),
    attraction('attraction', 'Attractions'),
    grocery('grocery', 'Groceries'),
    medical('medical', 'Pharmacy'),
    transit('transit', 'Transit');

    const NearbyCategory(this.query, this.label);

    /// The chip's word, in the reader's language.
    ///
    /// [label] stays as it is: it is the English fallback and some of it is used where there
    /// is no context. The ids in [query] are the contract with api-v2 and never change.
    String labelOf(AppLocalizations t) => switch (this) {
        NearbyCategory.all        => t.property_nearby_categories_all,
        NearbyCategory.restaurant => t.property_nearby_categories_restaurant,
        NearbyCategory.cafe       => t.property_nearby_categories_cafe,
        NearbyCategory.attraction => t.property_nearby_categories_attraction,
        NearbyCategory.grocery    => t.property_nearby_categories_grocery,
        NearbyCategory.medical    => t.property_nearby_categories_medical,
        NearbyCategory.transit    => t.property_nearby_categories_transit,
    };

    /// What api-v2 expects; it maps each to a list of Google types.
    final String query;

    /// What a person reads. Literals because V2's own filter labels are literals.
    final String label;
}

class NearbyApi {
    NearbyApi({HttpClientAdapter? client}) : _client = client ?? HttpClientAdapter();

    final HttpClientAdapter _client;

    static const _options = HttpRequestOptions(useMobileApiKey: true, requiresAuth: false);

    /// Places within [radius] metres of a point.
    ///
    /// Empty on failure rather than throwing: the explorer is one section of a page that is
    /// perfectly readable without it, and api-v2 answers 503 when it has no Places key —
    /// which is a configuration fact, not something to put in front of a traveller.
    Future<List<NearbyPlace>> around(
        double latitude,
        double longitude, {
        NearbyCategory category = NearbyCategory.all,
        int radius = 3000,
    }) async {
        try {
            final res = await _client.get(
                '/api/v2/hotels/nearby?lat=$latitude&lng=$longitude'
                '&category=${category.query}&radius=$radius',
                options: _options,
            );
            final features = res is Map<String, dynamic> ? res['features'] : null;
            if (features is! List) return const [];

            return features
                .whereType<Map<String, dynamic>>()
                .map(NearbyPlace.fromFeature)
                .whereType<NearbyPlace>()
                .toList();
        } catch (_) {
            return const [];
        }
    }
}

/// The app's instance. Replaced in tests.
NearbyApi nearbyApi = NearbyApi();
