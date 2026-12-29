import 'package:cheapest_go_mobile/shared/lib/env.dart';
import 'package:cheapest_go_mobile/shared/lib/http.dart';

/// Golf as api-v2 answers it: courses, their tee times, and the customer's own bookings. The web's
/// half is `src/features/golf`. Every price arrives already in the brand's currency; nothing here
/// converts one.

num _num(Object? v) => v is num ? v : num.tryParse('$v') ?? 0;
num? _numOrNull(Object? v) => v == null ? null : _num(v);
String? _text(Object? v) {
    final s = v?.toString().trim() ?? '';
    return s.isEmpty ? null : s;
}

List<Map<String, dynamic>> _rows(Object? v) =>
    [for (final r in v is List ? v : const []) if (r is Map) r.cast<String, dynamic>()];

class Course {
    const Course({
        required this.slug,
        required this.name,
        required this.city,
        required this.country,
        required this.currency,
        this.address,
        this.description = '',
        this.holes = 18,
        this.par,
        this.greenFeeFrom,
        this.images = const [],
        this.amenities = const [],
        this.timezone,
        this.bookingWindowDays = 0,
        this.freeCancelHours = 0,
        this.bookable = false,
    });

    final String slug;
    final String name;
    final String city;
    final String country;
    final String? address;
    final String description;
    final int holes;
    final int? par;

    /// A guide per player, never a quote.
    final num? greenFeeFrom;
    final String currency;

    /// In display order; the first is the cover.
    final List<String> images;
    final List<String> amenities;
    final String? timezone;
    final int bookingWindowDays;
    final int freeCancelHours;

    /// It has tee times to show. Otherwise the team is asked.
    final bool bookable;

    /// "Kutchan · Japan", without an empty city.
    String get place => [city, country].where((s) => s.isNotEmpty).join(' · ');

    static Course? tryParse(Map<String, dynamic> m) {
        final slug = _text(m['slug']);
        final name = _text(m['name']);
        if (slug == null || name == null) return null;
        return Course(
            slug: slug,
            name: name,
            city: _text(m['city']) ?? '',
            country: _text(m['country']) ?? '',
            address: _text(m['address']),
            description: _text(m['description']) ?? '',
            holes: _num(m['holes']).toInt(),
            par: _numOrNull(m['par'])?.toInt(),
            greenFeeFrom: _numOrNull(m['greenFeeFrom']),
            currency: _text(m['currency']) ?? brandCurrency,
            images: [for (final u in m['imageUrls'] as List? ?? const []) '$u'],
            amenities: [for (final a in m['amenities'] as List? ?? const []) '$a'],
            timezone: _text(m['timezone']),
            bookingWindowDays: _num(m['bookingWindowDays']).toInt(),
            freeCancelHours: _num(m['freeCancelHours']).toInt(),
            bookable: m['bookable'] == true,
        );
    }
}

class CourseList {
    const CourseList({required this.courses, required this.countries});

    final List<Course> courses;
    final List<String> countries;
}

class TeeTime {
    const TeeTime({required this.id, required this.localTime, required this.spotsLeft, this.perPlayer, this.currency});

    final String id;

    /// "07:30" on the course's clock.
    final String localTime;
    final int spotsLeft;

    /// All-in for one player; null without a rate, and then it cannot be booked here.
    final num? perPlayer;
    final String? currency;

    bool bookableFor(int players) => perPlayer != null && spotsLeft >= players;
}

/// One day of tee times on the course's own calendar. Dates are "YYYY-MM-DD".
class TeeDay {
    const TeeDay({
        required this.date,
        required this.firstDate,
        required this.lastDate,
        required this.times,
        this.openDates,
    });

    final String date;
    final String firstDate;
    final String lastDate;
    final List<TeeTime> times;

    /// The days with tee times; null when they are not known, and then any day can be picked.
    final List<String>? openDates;

    static TeeDay parse(Map<String, dynamic> m) => TeeDay(
        date: '${m['date']}',
        firstDate: '${m['firstDate']}',
        lastDate: '${m['lastDate']}',
        openDates: m['openDates'] is List ? [for (final d in m['openDates'] as List) '$d'] : null,
        times: [
            for (final r in _rows(m['teeTimes']))
                TeeTime(
                    id: '${r['id']}',
                    localTime: '${r['localTime']}',
                    spotsLeft: _num(r['spotsLeft']).toInt(),
                    perPlayer: _numOrNull(r['allInPerPlayer']),
                    currency: _text(r['currency']),
                ),
        ],
    );
}

/// Caddies, carts and the rest, as a course offers them and as a booking holds them.
class ExtraOffer {
    const ExtraOffer(this.code, this.price);

    final String code;
    final num price;
}

class ExtraLine {
    const ExtraLine(this.code, this.quantity, this.total);

    final String code;
    final int quantity;
    final num total;
}

List<ExtraLine> _lines(Object? v) => [
    for (final r in _rows(v)) ExtraLine('${r['code']}', _num(r['quantity']).toInt(), _num(r['total'])),
];

/// The lines of a price, always api-v2's own figures: what is shown is what the card is asked for.
class RoundPrice {
    const RoundPrice({
        required this.currency,
        required this.greenFee,
        required this.serviceFee,
        required this.total,
        this.extras = const [],
    });

    final String currency;
    final num greenFee;
    final List<ExtraLine> extras;
    final num serviceFee;
    final num total;

    /// [was] fills in anything a refusal leaves out.
    static RoundPrice parse(Map<String, dynamic> m, [RoundPrice? was]) => RoundPrice(
        currency: _text(m['currency']) ?? was?.currency ?? brandCurrency,
        greenFee: _numOrNull(m['greenFee']) ?? was?.greenFee ?? 0,
        extras: m['extras'] is List ? _lines(m['extras']) : was?.extras ?? const [],
        serviceFee: _numOrNull(m['serviceFee']) ?? was?.serviceFee ?? 0,
        total: _numOrNull(m['total']) ?? was?.total ?? 0,
    );
}

/// Where a round is played.
class RoundCourse {
    const RoundCourse({
        required this.slug,
        required this.name,
        required this.city,
        required this.country,
        this.image,
        this.address,
        this.timezone,
    });

    final String slug;
    final String name;
    final String city;
    final String country;
    final String? image;
    final String? address;
    final String? timezone;

    static RoundCourse parse(Object? json, {String? timezone}) {
        final m = json is Map ? json.cast<String, dynamic>() : const <String, dynamic>{};
        return RoundCourse(
            slug: _text(m['slug']) ?? '',
            name: _text(m['name']) ?? '',
            city: _text(m['city']) ?? '',
            country: _text(m['country']) ?? '',
            image: _text(m['imageUrl']),
            address: _text(m['address']),
            timezone: _text(m['timezone']) ?? timezone,
        );
    }
}

class TeeQuote {
    const TeeQuote({
        required this.course,
        required this.startsAt,
        required this.price,
        required this.offers,
        this.freeCancelUntil,
    });

    final RoundCourse course;

    /// The moment itself, in UTC.
    final DateTime startsAt;
    final RoundPrice price;

    /// Everything the course offers, each priced per item.
    final List<ExtraOffer> offers;
    final DateTime? freeCancelUntil;

    TeeQuote withPrice(RoundPrice price) => TeeQuote(
        course: course, startsAt: startsAt, price: price, offers: offers, freeCancelUntil: freeCancelUntil);

    static TeeQuote parse(Map<String, dynamic> m) => TeeQuote(
        course: RoundCourse.parse(m['course'], timezone: _text(m['timezone'])),
        startsAt: DateTime.parse('${m['startsAt']}').toUtc(),
        price: RoundPrice.parse(m),
        offers: [for (final r in _rows(m['extraOffers'])) ExtraOffer('${r['code']}', _num(r['price']))],
        freeCancelUntil: DateTime.tryParse('${m['freeCancelUntil']}')?.toUtc(),
    );
}

/// The spots just taken. No client secret means the card was already authorised.
class HeldRound {
    const HeldRound({required this.reference, required this.price, required this.holdExpiresAt, this.clientSecret});

    final String reference;
    final String? clientSecret;
    final DateTime holdExpiresAt;
    final RoundPrice price;

    static HeldRound parse(Map<String, dynamic> m) => HeldRound(
        reference: '${m['reference']}',
        clientSecret: _text(m['clientSecret']),
        holdExpiresAt: DateTime.parse('${m['holdExpiresAt']}').toUtc(),
        price: RoundPrice.parse(m),
    );
}

class GolfRound {
    const GolfRound({
        required this.reference,
        required this.teeTimeId,
        required this.status,
        required this.players,
        required this.leadName,
        required this.contactEmail,
        required this.course,
        required this.startsAt,
        required this.price,
        this.closeReason,
        this.contactPhone,
        this.playerNames = const [],
        this.holdExpiresAt,
        this.decideBy,
        this.freeCancelUntil,
        this.refundAmount = 0,
        this.cancellable = false,
        this.receipt,
    });

    final String reference;
    final String teeTimeId;

    /// held, requested, confirmed, expired, declined or cancelled.
    final String status;
    final String? closeReason;
    final int players;
    final String leadName;
    final String contactEmail;
    final String? contactPhone;
    final List<String> playerNames;
    final RoundCourse course;
    final DateTime startsAt;
    final RoundPrice price;
    final DateTime? holdExpiresAt;
    final DateTime? decideBy;
    final DateTime? freeCancelUntil;
    final num refundAmount;

    /// Whether cancelling works right now: api-v2's to say.
    final bool cancellable;

    /// 'paid' or 'refunded' once there is a receipt to download.
    final String? receipt;

    static GolfRound parse(Map<String, dynamic> m) {
        DateTime? at(String key) => DateTime.tryParse('${m[key]}')?.toUtc();
        return GolfRound(
            reference: '${m['reference']}',
            teeTimeId: '${m['teeTimeId']}',
            status: '${m['status']}',
            closeReason: _text(m['closeReason']),
            players: _num(m['players']).toInt(),
            leadName: _text(m['leadName']) ?? '',
            contactEmail: _text(m['contactEmail']) ?? '',
            contactPhone: _text(m['contactPhone']),
            playerNames: [for (final n in m['playerNames'] as List? ?? const []) '$n'],
            course: RoundCourse.parse(m['course']),
            startsAt: DateTime.parse('${m['startsAt']}').toUtc(),
            price: RoundPrice.parse(m),
            holdExpiresAt: at('holdExpiresAt'),
            decideBy: at('decideBy'),
            freeCancelUntil: at('freeCancelUntil'),
            refundAmount: _num(m['refundAmount']),
            cancellable: m['cancellable'] == true,
            receipt: _text(m['receipt']),
        );
    }
}

class GolfApi {
    GolfApi({HttpClientAdapter? client}) : _client = client ?? HttpClientAdapter();

    final HttpClientAdapter _client;

    static const _open = HttpRequestOptions(useMobileApiKey: true, requiresAuth: false);
    static const _signedIn = HttpRequestOptions(useMobileApiKey: true);

    static String _path(String path, [Map<String, String?> query = const {}]) => Uri(
        path: '/api/v2/golf/$path',
        queryParameters: query.isEmpty ? null : {for (final e in query.entries) e.key: ?e.value},
    ).toString();

    static Map<String, dynamic> _data(dynamic res) => ((res as Map)['data'] as Map).cast<String, dynamic>();

    Future<CourseList> courses({String? country}) async {
        final data = _data(await _client.get(
            _path('courses', {'country': country, 'currency': brandCurrency}), options: _open));
        return CourseList(
            courses: _rows(data['courses']).map(Course.tryParse).nonNulls.toList(),
            countries: [for (final c in data['countries'] as List? ?? const []) '$c'],
        );
    }

    /// One published course; null for one a customer may not see.
    Future<Course?> course(String slug) async => Course.tryParse(_data(await _client.get(
        _path('courses/${Uri.encodeComponent(slug)}', {'currency': brandCurrency}), options: _open)));

    /// One day, priced for [players]. With no [date], the first day that has a tee time.
    Future<TeeDay> teeTimes(String slug, {String? date, required int players}) async =>
        TeeDay.parse(_data(await _client.get(
            _path('courses/${Uri.encodeComponent(slug)}/tee-times',
                {'date': date, 'players': '$players', 'currency': brandCurrency}),
            options: _open)));

    Future<TeeQuote> quote(String teeTimeId, {required int players, Map<String, int> extras = const {}}) async =>
        TeeQuote.parse(_data(await _client.get(
            _path('tee-times/${Uri.encodeComponent(teeTimeId)}/quote', {
                'players': '$players',
                'currency': brandCurrency,
                'extras': extras.isEmpty ? null : extras.entries.map((e) => '${e.key}:${e.value}').join(','),
            }),
            options: _open)));

    /// Takes the spots and opens the payment. [shown] is the price the customer saw: they are never
    /// asked for more, and one that moved comes back as `PRICE_CHANGED`.
    Future<HeldRound> start({
        required String teeTimeId,
        required int players,
        required String leadName,
        required String contactPhone,
        required List<String> playerNames,
        required RoundPrice shown,
        String? contactEmail,
    }) async => HeldRound.parse(_data(await _client.post(
        _path('bookings'),
        body: {
            'teeTimeId': teeTimeId,
            'players': players,
            'leadName': leadName,
            'contactPhone': contactPhone,
            'playerNames': playerNames,
            'currency': shown.currency,
            'shownTotal': shown.total,
            'extras': [for (final e in shown.extras) {'code': e.code, 'quantity': e.quantity}],
            'contactEmail': ?contactEmail,
        },
        options: _signedIn)));

    /// The customer's own booking, brought up to date with the payment.
    Future<GolfRound> booking(String reference) async => GolfRound.parse(_data(
        await _client.get(_path('bookings/${Uri.encodeComponent(reference)}'), options: _signedIn)));

    Future<GolfRound> cancel(String reference) async => GolfRound.parse(_data(
        await _client.post(_path('bookings/${Uri.encodeComponent(reference)}/cancel'), options: _signedIn)));

    /// How many hotels the catalogue holds for a place; 0 when it cannot be said.
    Future<int> hotelsIn(String city, String? countryCode) async {
        try {
            final res = await _client.get(
                Uri(path: '/api/v2/hotels/count', queryParameters: {'city': city, 'cc': ?countryCode}).toString(),
                options: _open,
            );
            return res is Map ? _num(res['count']).toInt() : 0;
        } catch (_) {
            return 0;
        }
    }

    /// The receipt, as a PDF.
    Future<List<int>> receipt(String reference) =>
        _client.getBytes(_path('bookings/${Uri.encodeComponent(reference)}/receipt'), options: _signedIn);
}

/// The app's instance. Replaced in tests.
GolfApi golfApi = GolfApi();
