import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/shared/search/nearby_api.dart';

/// Google's terms require the author to be named wherever one of its photos is shown, and the
/// viewer to be able to open the original. The API sends the credit as a fragment of HTML and
/// a Maps link; these hold the parsing of the first and the rule that binds it to the photo.
void main() {
    Map<String, dynamic> feature({
        Object? attributions,
        String? photoReference = 'ref-1',
        String? mapsUri = 'https://www.google.com/maps/place/?q=place_id:abc',
    }) => {
            'geometry': {'coordinates': [121.0, 14.5]},
            'properties': {
                'place_id': 'abc',
                'name': 'Jollibee',
                'category': 'restaurant',
                'photoReference': ?photoReference,
                'photoAttributions': ?attributions,
                'mapsUri': ?mapsUri,
            },
        };

    group('the photo credit', () {
        test('is the author name, without the markup Google wraps it in', () {
            final place = NearbyPlace.fromFeature(feature(
                attributions: ['<a href="https://maps.google.com/maps/contrib/1">Ana Cruz</a>'],
            ))!;
            expect(place.photoCredit, 'Ana Cruz');
        });

        test('survives a bare name with no anchor', () {
            final place = NearbyPlace.fromFeature(feature(attributions: ['Ana Cruz']))!;
            expect(place.photoCredit, 'Ana Cruz');
        });

        test('is absent when Google sent none', () {
            expect(NearbyPlace.fromFeature(feature(attributions: []))!.photoCredit, isNull);
            expect(NearbyPlace.fromFeature(feature())!.photoCredit, isNull);
        });

        test('is absent rather than wrong when the entry is not a string', () {
            expect(NearbyPlace.fromFeature(feature(attributions: [42]))!.photoCredit, isNull);
        });
    });

    group('the photo address', () {
        const api = 'https://dev.cheapestgo.com';

        test('is built only when there is a credit to show beside it', () {
            // The rule that keeps the two together. A photo with nobody named is one this app
            // is not allowed to display, so it is never given an address to load.
            final credited = NearbyPlace.fromFeature(feature(attributions: ['<a href="x">Ana</a>']))!;
            final uncredited = NearbyPlace.fromFeature(feature(attributions: []))!;

            expect(credited.photoUri(api), isNotNull);
            expect(uncredited.photoUri(api), isNull);
        });

        test('is absent when there is no photo at all', () {
            final place = NearbyPlace.fromFeature(
                feature(photoReference: null, attributions: ['<a href="x">Ana</a>']))!;
            expect(place.photoUri(api), isNull);
        });

        test('goes to our own proxy, carrying the reference, never to Google directly', () {
            // The key is server side, which is the whole reason the proxy exists.
            final place = NearbyPlace.fromFeature(feature(attributions: ['<a href="x">Ana</a>']))!;
            final uri = place.photoUri(api)!;

            expect(uri.host, 'dev.cheapestgo.com');
            expect(uri.path, '/api/v2/photos/poi');
            expect(uri.queryParameters['photo_reference'], 'ref-1');
            expect(uri.queryParameters['placeId'], 'abc');
            expect(uri.toString(), isNot(contains('googleapis')));
            expect(uri.toString(), isNot(contains('key=')));
        });
    });

    test('the place keeps a way back to the original on Google Maps', () {
        final place = NearbyPlace.fromFeature(feature(attributions: ['<a href="x">Ana</a>']))!;
        expect(place.mapsUri, 'https://www.google.com/maps/place/?q=place_id:abc');
    });
}
