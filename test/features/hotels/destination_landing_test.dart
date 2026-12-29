import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/search/popular_destinations.dart';

/// V2's `/destinations/:slug` pages, and what each asks the hotel search for.
void main() {
  test('a place V2 has no entry for is named from its link', () {
    expect(destinationFromSlug('bali-indonesia'), 'Bali Indonesia');
    expect(destinationForSlug('da-lat')!.name, 'Da Lat');
    expect(destinationForSlug('--'), isNull);
  });

  test('every place is held to its country', () {
    expect(popularDestinations, hasLength(20));
    for (final MapEntry(:key, :value) in popularDestinations.entries) {
      expect(value.id, key);
      expect(value.countryCode, hasLength(2), reason: key);
    }
  });

  test('a province, a country and an island are not searched as cities', () {
    expect(destinationForSlug('ho-chi-minh')!.name, 'Ho Chi Minh City');
    expect(destinationForSlug('ho-chi-minh')!.searchRung, 'city');
    expect(destinationForSlug('palawan')!.searchRung, 'province');
    expect(destinationForSlug('bali')!.searchRung, 'province');
    expect(destinationForSlug('maldives')!.searchRung, 'country');
    final siargao = destinationForSlug('siargao')!;
    expect(siargao.startsNearby, isTrue);
    expect(siargao.canIncludeNearby, isTrue);
  });

  test('the place is named in the language being shown', () async {
    final ko = await AppLocalizations.delegate.load(const Locale('ko'));
    expect(destinationLabel(ko, destinationForSlug('boracay')!), '보라카이');
    expect(destinationLabel(ko, destinationForSlug('da-lat')!), 'Da Lat');
  });

  test('the stay is the next Friday to Sunday, never today or tomorrow', () {
    // Monday 28 December 2026.
    for (final (day, friday) in [(28, 1), (30, 1), (31, 8)]) {
      final (checkIn, checkOut) = defaultStay(DateTime(2026, 12, day, 9));
      expect(checkIn, DateTime(2027, 1, friday), reason: 'from the ${day}th');
      expect(checkOut, DateTime(2027, 1, friday + 2));
    }
    expect(defaultStay(DateTime(2027)).$1, DateTime(2027, 1, 8));
  });
}
