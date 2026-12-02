import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/features/hotels/lib/checkout_route.dart';

/// A real TravelgateX offer id, trimmed in the middle but keeping both the length and the
/// characters that matter: `!`, `~`, `|` and — the one that broke this — `#`.
const _tgxOfferId =
    'TGX:33!~|a0!~|b261230!~|c261231!~|d13295057!~|enomeal!~|f0!~|gKR!~|hKR!~|ien!~|jUSD!'
    '~|k0!~|l38327!~|m13295057!~|nnomeal!~|nOTV!~|o1!~|p0!~|x01120925!~|M2006!~|N0!~|Ofalse'
    '!~|PPHP!~|Q!~|R0!~|S!~|T!~|z1#232300600000!~|A232300600000!~|B232300600000!~|C30!~'
    '|EDeluxe Double room!~|G1!~|Hcurrency!~|IPHP!~|HoptPrice!~|I2006.00!~|tOK!~|uSith!~|v0';

void main() {
    group('the checkout address', () {
        test('carries a supplier offer id through whole', () {
            final route = checkoutRoute(hotelId: '13295057', offerId: _tgxOfferId);
            final parsed = Uri.parse(route);

            expect(parsed.queryParameters['room'], _tgxOfferId);
            expect(parsed.queryParameters['hotel'], '13295057');
        });

        test('survives the `#` that used to cut it in half', () {
            // The regression itself. A `#` opens a URI's fragment, so the raw id arrived at
            // the checkout truncated at the first one — 826 characters down to 199. No offer
            // matched what came back, so no rate could be locked on any TravelgateX stay.
            expect(_tgxOfferId, contains('#'));

            final raw = Uri.parse('/checkout?hotel=13295057&room=$_tgxOfferId');
            expect(raw.queryParameters['room'], isNot(_tgxOfferId),
                reason: 'if this ever passes, the id no longer needs encoding');
            expect(raw.fragment, isNotEmpty);

            final encoded = Uri.parse(checkoutRoute(hotelId: '13295057', offerId: _tgxOfferId));
            expect(encoded.fragment, isEmpty);
            expect(encoded.queryParameters['room'], hasLength(_tgxOfferId.length));
        });

        test('leaves a plain id recognisable', () {
            // The fake catalogue's ids look like this, which is why the tests were quiet.
            final parsed = Uri.parse(checkoutRoute(hotelId: 'mnl-t3-garden', offerId: 'twin'));
            expect(parsed.queryParameters, {'hotel': 'mnl-t3-garden', 'room': 'twin'});
        });
    });
}
