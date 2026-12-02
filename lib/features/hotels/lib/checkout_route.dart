/// The address of the checkout for one offer.
///
/// Its own function, and tested, because the ids it carries are not tidy identifiers. A
/// supplier's offer id is a token: TravelgateX's runs to roughly 800 characters of `!~|`
/// and, in the middle of it, a `#`.
///
/// A `#` begins a URI's fragment. Interpolated raw, an 826-character token reached the
/// checkout as its first 199 characters, no offer in the catalogue matched what came back,
/// and the rate could never be locked — on every TravelgateX stay. Nothing caught it: the
/// fake catalogue the tests run against uses ids like `twin`, which survive anything.
///
/// [Uri.encodeComponent] rather than [Uri.encodeFull], which leaves `#` alone because it is
/// a URI delimiter — exactly the character that has to stop being one here.
String checkoutRoute({required String hotelId, required String offerId}) =>
    '/checkout?hotel=${Uri.encodeComponent(hotelId)}'
    '&room=${Uri.encodeComponent(offerId)}';
