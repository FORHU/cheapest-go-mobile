import 'package:cheapest_go_mobile/features/golf/api/golf_api.dart';

Map<String, dynamic> courseJson({String slug = 'bayshore', String name = 'Bayshore Links', bool bookable = true}) => {
  'slug': slug, 'name': name, 'city': 'Lapu-Lapu', 'country': 'Philippines',
  'address': 'Punta Engaño Road, Lapu-Lapu, Cebu', 'description': 'By the sea.\n\nEighteen holes.',
  'holes': 18, 'par': 72, 'greenFeeFrom': 95000, 'currency': 'KRW', 'imageUrls': <String>[],
  'amenities': ['caddie', 'cart', 'unknown'], 'timezone': 'Asia/Manila', 'bookingWindowDays': 14,
  'freeCancelHours': 48, 'bookable': bookable,
};

Map<String, dynamic> dayJson({String date = '2099-03-02', bool empty = false}) => {
  'date': date, 'firstDate': '2099-03-01', 'lastDate': '2099-03-04',
  'openDates': ['2099-03-02', '2099-03-04'],
  'teeTimes': empty ? <Object>[] : [
    {'id': 'early', 'localTime': '06:40', 'spotsLeft': 4, 'allInPerPlayer': 90000, 'currency': 'KRW'},
    {'id': 'late', 'localTime': '13:20', 'spotsLeft': 2, 'allInPerPlayer': 110000, 'currency': 'KRW'},
    {'id': 'dusk', 'localTime': '16:30', 'spotsLeft': 1, 'allInPerPlayer': 70000, 'currency': 'KRW'},
  ],
};

/// 2099-03-01 22:40 UTC is 06:40 on the 2nd in Manila.
const teeOff = '2099-03-01T22:40:00.000Z';

Map<String, dynamic> priceJson(num total, {List<Object> extras = const []}) => {
  'currency': 'KRW', 'greenFee': total - 5000, 'extras': extras, 'serviceFee': 5000, 'total': total,
};

Map<String, dynamic> bookingJson(String status, {bool cancellable = true, String? closeReason, num refund = 0}) => {
  'reference': 'CG-GOLF1', 'teeTimeId': 'early', 'status': status, 'closeReason': closeReason, 'players': 2,
  'leadName': 'Clyde A', 'contactEmail': 'golfer@example.com', 'contactPhone': '+82 1012345678', 'playerNames': ['Sam'],
  'startsAt': teeOff, 'holdExpiresAt': '2099-01-01T00:15:00.000Z', 'decideBy': '2099-01-03T00:00:00.000Z',
  'freeCancelUntil': '2099-02-27T22:40:00.000Z', 'refundAmount': refund, 'cancellable': cancellable,
  'receipt': status == 'confirmed' ? 'paid' : null,
  'course': {'slug': 'bayshore', 'name': 'Bayshore Links', 'city': 'Lapu-Lapu', 'country': 'Philippines',
    'timezone': 'Asia/Manila', 'address': 'Punta Engaño Road, Lapu-Lapu, Cebu'},
  ...priceJson(185000),
};

class FakeGolfApi extends GolfApi {
  FakeGolfApi();

  final asked = <String>[];
  Object? startThrows;
  Map<String, dynamic>? sent;
  Duration hold = const Duration(minutes: 15);
  List<String> statuses = ['requested'];
  int bookingReads = 0;

  @override
  Future<CourseList> courses({String? country}) async {
    asked.add('courses:$country');
    return CourseList(
      courses: [
        Course.tryParse(courseJson())!,
        if (country == null) Course.tryParse(courseJson(slug: 'niseko', name: 'Niseko Hills', bookable: false))!,
      ],
      countries: const ['Japan', 'Philippines'],
    );
  }

  @override
  Future<Course?> course(String slug) async => Course.tryParse(courseJson(slug: slug, bookable: slug != 'niseko'));

  @override
  Future<TeeDay> teeTimes(String slug, {String? date, required int players}) async {
    asked.add('times:$date:$players');
    return TeeDay.parse(dayJson(date: date ?? '2099-03-02'));
  }

  @override
  Future<TeeQuote> quote(String teeTimeId, {required int players, Map<String, int> extras = const {}}) async {
    asked.add('quote:$teeTimeId:$players:$extras');
    final carts = extras['cart'] ?? 0;
    return TeeQuote.parse({
      'course': {'slug': 'bayshore', 'name': 'Bayshore Links', 'city': 'Lapu-Lapu', 'country': 'Philippines'},
      'timezone': 'Asia/Manila', 'startsAt': teeOff, 'freeCancelUntil': '2099-02-27T22:40:00.000Z',
      'extraOffers': [{'code': 'cart', 'price': 20000}],
      ...priceJson(90000 * players + 5000 + carts * 20000, extras: [
        if (carts > 0) {'code': 'cart', 'quantity': carts, 'total': carts * 20000},
      ]),
    });
  }

  @override
  Future<HeldRound> start({
    required String teeTimeId, required int players, required String leadName, required String contactPhone,
    required List<String> playerNames, required RoundPrice shown, String? contactEmail,
  }) async {
    sent = {
      'teeTimeId': teeTimeId, 'players': players, 'leadName': leadName, 'contactPhone': contactPhone,
      'playerNames': playerNames, 'shownTotal': shown.total, 'extras': {for (final e in shown.extras) e.code: e.quantity},
      'contactEmail': contactEmail,
    };
    final refusal = startThrows;
    startThrows = null;
    if (refusal != null) throw refusal;
    return HeldRound(
      reference: 'CG-GOLF1', clientSecret: 'pi_secret', price: shown, holdExpiresAt: DateTime.now().add(hold));
  }

  @override
  Future<GolfRound> booking(String reference) async {
    final status = statuses[bookingReads < statuses.length ? bookingReads : statuses.length - 1];
    bookingReads++;
    return GolfRound.parse(bookingJson(status));
  }

  @override
  Future<GolfRound> cancel(String reference) async {
    asked.add('cancel:$reference');
    return GolfRound.parse(bookingJson('cancelled', closeReason: 'cancelled_by_customer', refund: 185000));
  }

  @override
  Future<int> hotelsIn(String city, String? countryCode) async => city == 'Cebu' && countryCode == 'PH' ? 40 : 0;
}
