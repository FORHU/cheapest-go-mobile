import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/features/golf/api/golf_api.dart';
import 'package:cheapest_go_mobile/features/golf/components/golf_trip_extras.dart';
import 'package:cheapest_go_mobile/features/golf/lib/golf_rules.dart';

import 'golf_fakes.dart';

/// The rules golf is booked by, as the web has them.
void main() {
  final times = TeeDay.parse(dayJson()).times;

  test('the lowest price is marked only among times this party can book', () {
    expect(lowestPriced(times, 1), {'dusk'});
    // One spot is not enough for two, so its price is not theirs to have.
    expect(lowestPriced(times, 2), {'early'});
    expect(lowestPriced(times, 4), isEmpty);
    expect(commonPrice(times, 2), isNull);
    expect(commonPrice(times, 4)!.id, 'early');
  });

  test('the parts of the day', () {
    expect(['06:40', '11:59', '12:00', '15:59', '16:00'].map(periodOf), [
      TeePeriod.morning, TeePeriod.morning, TeePeriod.afternoon, TeePeriod.afternoon, TeePeriod.twilight,
    ]);
  });

  test('a tee time reads on the course\'s clock, wherever the phone is', () {
    final at = DateTime.parse(teeOff);
    final clock = roundClock(at, 'Asia/Manila');
    expect((clock.time, clock.onCourseClock), ('6:40 AM', true));
    expect(roundDay(at, 'Asia/Manila'), '2099-03-02');
    // A clock the app does not hold is not guessed at.
    expect(roundClock(at, 'America/New_York').onCourseClock, isFalse);
  });

  test('extras go through the address and back', () {
    final extras = parseExtras('cart:1,club_rental:2,helicopter:1,caddie:0,lessons:x');
    expect(extras, {'cart': 1, 'club_rental': 2});
    expect(formatExtras(extras), 'club_rental:2,cart:1');
  });

  test('where a booking stands', () {
    int? at(String status, DateTime now) => stepsDone(GolfRound.parse(bookingJson(status)), now);
    final before = DateTime.utc(2099);
    expect(['held', 'requested', 'confirmed', 'declined'].map((s) => at(s, before)), [0, 1, 3, null]);
    expect(at('confirmed', DateTime.utc(2099, 4)), 4);
  });

  test('a hotel is looked for in the town, then the larger areas the address names', () {
    expect(stayCandidates('Lapu-Lapu', 'Punta Engaño Road, Lapu-Lapu, Cebu'), ['Lapu-Lapu', 'Cebu']);
    expect(stayCandidates('Clark', null), ['Clark']);
    expect(countryCodeOf('Philippines'), 'PH');
  });

  test('phone numbers', () {
    expect(isPhoneNumber('010-1234 5678'), isTrue);
    expect(isPhoneNumber('12345'), isFalse);
    expect(isPhoneNumber('call me'), isFalse);
  });

  test('a day strip crosses a month without losing a day', () {
    expect(eachDay('2099-02-27', '2099-03-02'), ['2099-02-27', '2099-02-28', '2099-03-01', '2099-03-02']);
  });
}
