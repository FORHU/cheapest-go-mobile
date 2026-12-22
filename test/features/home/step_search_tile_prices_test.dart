import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/app/theme/app_theme.dart';
import 'package:cheapest_go_mobile/features/home/api/featured_stays_api.dart';
import 'package:cheapest_go_mobile/features/home/components/step_search.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/lib/http.dart';
import 'package:cheapest_go_mobile/shared/utils/money.dart';

/// The stay tiles carry api-v2's promoted "from" price where there is one, as V2's do.
class _Prices extends FeaturedStaysApi {
  final asked = <String>[];

  @override
  Future<({num price, String currency})?> fromPrice(String city, String countryCode) async {
    asked.add('$city/$countryCode');
    return city == 'Seoul' ? (price: 98000, currency: 'KRW') : null;
  }
}

void main() {
  late FeaturedStaysApi original;
  late _Prices prices;

  setUp(() {
    original = featuredStaysApi;
    prices = _Prices();
    featuredStaysApi = prices;
  });

  tearDown(() => featuredStaysApi = original);

  testWidgets('a tile with a promoted stay shows its price, the others their usual caption', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      theme: AppTheme.light,
      home: const Scaffold(body: SingleChildScrollView(child: StepSearch(mode: StepMode.stays))),
    ));
    await tester.pumpAndSettle();

    expect(prices.asked, ['Seoul/KR', 'Tokyo/JP', 'Bali/ID', 'Oklahoma City/US']);
    expect(find.text('from ${formatMoney(98000, 'KRW')}'), findsOneWidget);
    expect(find.textContaining('from '), findsOneWidget);
  });

  test('reads the promoted stay, and treats a missing or priceless one as none', () async {
    Future<({num price, String currency})?> read(Object? body) =>
        FeaturedStaysApi(client: _Http(body)).fromPrice('Seoul', 'KR');

    expect(await read({'stay': {'name': 'Hotel', 'price': '120.5', 'currency': 'usd'}}), (price: 120.5, currency: 'USD'));
    expect(await read({'stay': null}), isNull);
    expect(await read({'stay': {'name': 'Hotel', 'price': 0}}), isNull);
    expect(await read(Exception('offline')), isNull);
  });
}

class _Http implements HttpClientAdapter {
  _Http(this.body);

  final Object? body;

  @override
  Future<dynamic> get(String url, {HttpRequestOptions? options}) async {
    expect(url, '/api/v2/hotels/featured?city=Seoul&cc=KR');
    if (body is Exception) throw body!;
    return body;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
