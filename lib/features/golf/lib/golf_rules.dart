import 'dart:math' as math;

import 'package:cheapest_go_mobile/features/golf/api/golf_api.dart';
import 'package:cheapest_go_mobile/shared/utils/format.dart';
import 'package:intl/intl.dart';

/// The rules golf is booked by, as the web states them in `src/features/golf/lib`.

/// A tee time takes up to four.
const golfParty = [1, 2, 3, 4];

/// An amount about to be charged, to the unit its currency has: `$210.37` is never shown as `$210`.
String golfMoney(num amount, String currency) => NumberFormat.simpleCurrency(
    locale: 'en_US', name: currency.toUpperCase()).format(amount);

enum TeePeriod { morning, afternoon, twilight }

/// The part of the day a tee time falls in, on the course's clock.
TeePeriod periodOf(String localTime) {
    final hour = int.tryParse(localTime.split(':').first) ?? 0;
    return hour < 12 ? TeePeriod.morning : hour < 16 ? TeePeriod.afternoon : TeePeriod.twilight;
}

/// The times at the day's lowest price that this party can book. Empty when every bookable time
/// costs the same, since marking them all would tell the golfer nothing.
Set<String> lowestPriced(List<TeeTime> times, int players) {
    final bookable = times.where((t) => t.bookableFor(players)).toList();
    if (bookable.length < 2) return const {};
    final low = bookable.map((t) => t.perPlayer!).reduce(math.min);
    if (bookable.every((t) => t.perPlayer == low)) return const {};
    return {for (final t in bookable) if (t.perPlayer == low) t.id};
}

/// The one time that stands for all of them when every bookable time costs the same.
TeeTime? commonPrice(List<TeeTime> times, int players) {
    final bookable = times.where((t) => t.bookableFor(players)).toList();
    if (bookable.isEmpty) return null;
    final first = bookable.first;
    return bookable.every((t) => t.perPlayer == first.perPlayer && t.currency == first.currency) ? first : null;
}

/// "YYYY-MM-DD" as a day with no zone: a tee-time date is a date on the course's clock.
DateTime courseDate(String date) => DateTime.parse('${date}T00:00:00Z');

String courseDateText(DateTime day) => DateFormat('yyyy-MM-dd').format(day);

/// Every date from [first] to [last], both included.
List<String> eachDay(String first, String last) {
    final end = courseDate(last);
    return [
        for (var d = courseDate(first); !d.isAfter(end); d = d.add(const Duration(days: 1))) courseDateText(d),
    ];
}

/// E.164 allows 15 digits; under six is nobody's number. The hotel and flight forms' own rule.
bool isPhoneNumber(String number) =>
    RegExp(r'^\d{6,15}$').hasMatch(number.trim().replaceAll(RegExp(r'[\s().-]'), ''));

/// Where a booking stands: how many of the four steps (card authorised, course confirms, card
/// charged, tee off) are behind it. Null for one that ended, which has no road ahead.
int? stepsDone(GolfRound b, DateTime now) => switch (b.status) {
    'held' => 0,
    'requested' => 1,
    'confirmed' => b.startsAt.isAfter(now) ? 3 : 4,
    _ => null,
};

/// How far ahead of UTC a course's clock runs, for the zones courses here are in, none of which
/// changes its clocks. Null for any other: the app carries no time-zone database, so a time there
/// is shown on the phone's own clock and says so.
const _offsets = <String, double>{
    'Asia/Manila': 8, 'Asia/Singapore': 8, 'Asia/Kuala_Lumpur': 8, 'Asia/Hong_Kong': 8, 'Asia/Taipei': 8,
    'Asia/Macau': 8, 'Asia/Shanghai': 8, 'Asia/Makassar': 8, 'Australia/Perth': 8,
    'Asia/Seoul': 9, 'Asia/Tokyo': 9, 'Asia/Jayapura': 9,
    'Asia/Bangkok': 7, 'Asia/Jakarta': 7, 'Asia/Ho_Chi_Minh': 7, 'Asia/Saigon': 7, 'Asia/Phnom_Penh': 7,
    'Asia/Vientiane': 7, 'Asia/Pontianak': 7,
    'Asia/Kolkata': 5.5, 'Asia/Colombo': 5.5, 'Asia/Dubai': 4, 'Indian/Maldives': 5, 'UTC': 0,
    'Australia/Brisbane': 10, 'Pacific/Guam': 10,
};

/// A moment as a golfer reads it: on the course's clock where that is known.
({String date, String time, bool onCourseClock}) roundClock(DateTime at, String? timezone) {
    final offset = _offsets[timezone];
    final d = offset == null ? at.toLocal() : at.toUtc().add(Duration(minutes: (offset * 60).round()));
    final two = NumberFormat('00');
    return (
        date: DateFormat.yMMMEd(Intl.defaultLocale).format(d),
        time: formatTeeTime('${two.format(d.hour)}:${two.format(d.minute)}'),
        onCourseClock: offset != null,
    );
}

/// The day a round is played, on the course's calendar.
String roundDay(DateTime at, String? timezone) {
    final offset = _offsets[timezone];
    return courseDateText(offset == null ? at.toLocal() : at.toUtc().add(Duration(minutes: (offset * 60).round())));
}

/// Google Maps searched for a course's name and address, since a course has no coordinates.
Uri courseMapUri(String name, String? address, String city, String country) =>
    Uri.https('www.google.com', '/maps/search/', {
        'api': '1',
        'query': [name, address ?? '', city, country].where((s) => s.isNotEmpty).join(', '),
    });

/// Extras as the checkout's address carries them: `club_rental:2,cart:1`.
Map<String, int> parseExtras(String? value) => {
    for (final part in (value ?? '').split(','))
        if (part.split(':') case [final code, final n] when golfExtras.contains(code) && (int.tryParse(n) ?? 0) > 0)
            code: int.parse(n),
};

String formatExtras(Map<String, int> extras) =>
    [for (final code in golfExtras) if ((extras[code] ?? 0) > 0) '$code:${extras[code]}'].join(',');

/// What a customer can add to a tee time, in the order it is listed.
const golfExtras = ['club_rental', 'caddie', 'cart', 'lessons', 'range_balls'];
