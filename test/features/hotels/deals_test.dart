import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/features/hotels/api/deals_api.dart';
import 'package:cheapest_go_mobile/features/hotels/views/deals_view.dart';
import 'package:cheapest_go_mobile/features/hotels/views/destination_landing_view.dart';
import 'package:cheapest_go_mobile/shared/lib/http.dart';

import '../../test_helpers.dart';

/// V2's discovery pages: `/deals`, read from api-v2's `hotel_deals` rows, and
/// `/destinations/:slug`, which names a search.
void main() {
  test('a deal row reads its own columns, and a row with no hotel or no price is left out', () {
    final deal = HotelDeal.fromJson({
      'hotel_code': 'H1',
      'name': 'Bayside Grand',
      'location': 'Malate, Manila',
      'price': '3200.00',
      'original_price': '4000.00',
      'currency': 'php',
      'stars': 4,
      'rating': '8.6',
      'image_url': 'https://img.test/1.jpg',
      'discount_pct': 20,
      'check_in': '2027-02-01',
      'check_out': '2027-02-03',
    })!;
    expect(deal.price, 3200);
    expect(deal.originalPrice, 4000);
    expect(deal.currency, 'PHP');
    expect(deal.rating, 8.6);
    expect(deal.checkIn, DateTime(2027, 2, 1));

    expect(HotelDeal.fromJson({'hotel_code': '', 'name': 'X', 'price': 10}), isNull);
    expect(HotelDeal.fromJson({'hotel_code': 'H2', 'name': 'X', 'price': 0}), isNull);
    // Only an https photo is drawn.
    expect(HotelDeal.fromJson({'hotel_code': 'H3', 'name': 'X', 'price': 5, 'image_url': 'http://x'})!.imageUrl, isNull);
  });

  testWidgets('the deals page lists them under V2 heading', (tester) async {
    final original = dealsApi;
    addTearDown(() => dealsApi = original);
    dealsApi = DealsApi(client: _Http({
      'deals': [
        {'hotel_code': 'H1', 'name': 'Bayside Grand', 'location': 'Manila', 'price': 3200, 'currency': 'PHP', 'discount_pct': 20},
      ],
    }));

    await pumpScreen(tester, const DealsView());
    await tester.pumpAndSettle();

    expect(find.text("Today's Best Hotel Deals"), findsOneWidget);
    expect(find.text('Bayside Grand'), findsOneWidget);
    expect(find.text('-20%'), findsOneWidget);
  });

  testWidgets('no deals says so', (tester) async {
    final original = dealsApi;
    addTearDown(() => dealsApi = original);
    dealsApi = DealsApi(client: _Http({'deals': []}));

    await pumpScreen(tester, const DealsView());
    await tester.pumpAndSettle();

    expect(find.text('No active deals right now'), findsOneWidget);
  });

  test('a destination slug names the search as V2 names it', () {
    expect(destinationFromSlug('bali-indonesia'), 'Bali Indonesia');
    expect(destinationFromSlug('boracay'), 'Boracay');
    expect(destinationFromSlug('--'), '');
  });
}

class _Http implements HttpClientAdapter {
  _Http(this.body);

  final Object body;

  @override
  Future<dynamic> get(String url, {HttpRequestOptions? options}) async {
    expect(url, '/api/v2/hotels/deals?limit=24');
    return body;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
