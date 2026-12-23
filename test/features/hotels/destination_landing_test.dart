import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/features/hotels/views/destination_landing_view.dart';

/// V2's `/destinations/:slug` names its search from the slug.
void main() {
  test('a destination slug names the search as V2 names it', () {
    expect(destinationFromSlug('bali-indonesia'), 'Bali Indonesia');
    expect(destinationFromSlug('boracay'), 'Boracay');
    expect(destinationFromSlug('--'), '');
  });
}
