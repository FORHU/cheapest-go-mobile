import 'dart:math' as math;

import 'package:cheapest_go_mobile/shared/lib/env.dart';
import 'package:cheapest_go_mobile/shared/lounges/lounges_api.dart';

/// The rules lounges are shown by, as the web states them (`terminal-lounges.ts`,
/// `booked-lounges.ts`, `loungepair.ts`, `lounge-filters.ts`, `lounges-page.ts`).

const loungePartnerName = 'LoungePair';

/// "3" from "3", "T3" or "Terminal 3". A name ("Main", "Concourse A") is no code, so null.
String? terminalCode(String? given) =>
    RegExp(r'^(?:terminal\s+|t)?(\d+[a-z]?|[a-z])$', caseSensitive: false)
        .firstMatch(given?.trim() ?? '')
        ?.group(1)
        ?.toUpperCase();

/// Whether LoungePair's name for where a lounge is ("Terminal 1 - Concourse D") puts it there.
bool isInTerminal(String? name, String code) =>
    RegExp(r'^(?:terminal\s+|t)([0-9a-z]+)\b', caseSensitive: false).firstMatch(name ?? '')?.group(1)?.toUpperCase() ==
    code;

enum SecuritySide { after, before }

/// Which side of security a lounge is on, from LoungePair's own words. Null when they do not say.
SecuritySide? securitySide(String? location) {
    final place = (location ?? '').toLowerCase();
    if (RegExp(r'\bafter security\b').hasMatch(place)) return SecuritySide.after;
    if (RegExp(r'\bbefore security\b').hasMatch(place)) return SecuritySide.before;
    if (RegExp(r'\bairside\b').hasMatch(place)) return SecuritySide.after;
    if (RegExp(r'\blandside\b').hasMatch(place)) return SecuritySide.before;
    return null;
}

/// The airports a page of flight results leaves from: the four that most of them do, the most
/// api-v2 answers for at once, in alphabetical order so that a new sort asks nothing new.
List<String> departureAirports(Iterable<String> origins) {
    final counts = <String, int>{};
    for (final code in origins) {
        if (code.isNotEmpty) counts[code] = (counts[code] ?? 0) + 1;
    }
    final codes = counts.keys.toList()
        ..sort((a, b) => counts[a] == counts[b] ? a.compareTo(b) : counts[b]!.compareTo(counts[a]!));
    return codes.take(4).toList()..sort();
}

/// The lounges in the terminal a flight leaves from.
class TerminalLounges {
    const TerminalLounges({required this.at, required this.terminal, required this.lounges});

    /// Everything LoungePair sells at the airport.
    final AirportLounges at;
    final String terminal;
    final List<Lounge> lounges;
}

/// Lounges only, not spas or meals. None when the airline names no terminal, names one without a
/// code, or has no lounges in it: a flight's lounges are never guessed at.
TerminalLounges? terminalLounges(List<AirportLounges> airports, String airport, String? terminal) {
    final code = terminalCode(terminal);
    final at = airports.where((a) => a.airport == airport).firstOrNull;
    if (code == null || at == null) return null;
    final lounges = at.lounges.where((l) => l.kind == LoungeKind.lounge && isInTerminal(l.terminal, code)).toList();
    return lounges.isEmpty ? null : TerminalLounges(at: at, terminal: code, lounges: lounges);
}

/// Whether any of them is not a lounge: then the section is "Airport lounges and more".
bool hasOtherKinds(Iterable<Lounge> lounges) => lounges.any((l) => l.kind != LoungeKind.lounge);

/// The LoungePair page of an offer with this brand's tag, which is what credits the visit. Null for
/// an address that is not LoungePair's own: the app opens nothing else from an answer.
Uri? loungePairLink(String raw) {
    final url = Uri.tryParse(raw);
    if (url == null || url.scheme != 'https' || url.userInfo.isNotEmpty) return null;
    if (url.host != 'www.loungepair.com' && url.host != 'loungepair.com') return null;
    if (!RegExp(r'^/?$|^/at/').hasMatch(url.path)) return null;
    return url.replace(queryParameters: {
        ...url.queryParameters,
        'ref': brandName == 'AirangGo' ? 'airango' : 'cheapestgo',
    });
}

// ── A booked trip ─────────────────────────────────────────────────────────────

/// One airport a booked trip leaves from, and the first flight out of it.
class BookedDeparture {
    const BookedDeparture({
        required this.airport,
        required this.destination,
        required this.leavesAt,
        this.terminal,
        this.home = false,
    });

    final String airport;

    /// Where that first flight goes, not where the trip does: a domestic hop before a flight abroad
    /// leaves from the domestic side.
    final String destination;

    /// On the airport's own clock.
    final DateTime? leavesAt;
    final String? terminal;

    /// The way home, on a trip of just two ways.
    final bool home;
}

/// Whether a booked flight has yet to leave. Its time is the airport's own clock, so this errs
/// towards yes by half a day, as far behind UTC as clocks run.
bool isStillAhead(BookedDeparture departure, DateTime now) {
    final at = departure.leavesAt;
    if (at == null) return false;
    final asUtc = DateTime.utc(at.year, at.month, at.day, at.hour, at.minute);
    return asUtc.add(const Duration(hours: 12)).isAfter(now.toUtc());
}

// ── The compare page ──────────────────────────────────────────────────────────

const maxLoungePeople = 9;

String loungeSearchPath({required String airport, required bool landing, required int people}) => Uri(
    path: '/lounges',
    queryParameters: {'airport': airport, 'way': landing ? 'in' : 'out', 'people': '$people'},
).toString();

/// What the page's address asks for: a flight's airport, or a lounge search of its own.
class LoungesPage {
    const LoungesPage({
        this.airport,
        this.landing = false,
        this.people = 1,
        this.fromFlight = false,
        this.home = false,
        this.origin,
        this.destination,
        this.date,
        this.travellers = 1,
    });

    /// Null when the address names none.
    final String? airport;
    final bool landing;

    /// The adults a pass is priced for.
    final int people;

    /// Opened from a flight's own lounges, whose search it goes back to.
    final bool fromFlight;
    final bool home;
    final String? origin;
    final String? destination;
    final DateTime? date;
    final int travellers;

    LoungesAsked get asked => LoungesAsked(
        [?airport],
        landing: landing,
        origin: origin,
        destination: destination,
    );

    factory LoungesPage.fromParams(Map<String, String> q) {
        int count(String key, int least) => math.max(least, int.tryParse(q[key] ?? '') ?? least);
        String? code(String? raw) {
            final v = (raw ?? '').trim();
            return RegExp(r'\(([A-Z]{3})\)$').firstMatch(v)?.group(1) ??
                (RegExp(r'^[A-Za-z]{3}$').hasMatch(v) ? v.toUpperCase() : null);
        }

        final airport = code(q['airport']);
        final origin = code(q['origin']);
        final destination = code(q['destination']);
        final back = q['return'] ?? '';
        // A flight search is only this airport's when the trip leaves from it.
        final home = back.isNotEmpty && airport == destination && airport != origin;
        if (airport != null && origin != null && destination != null && origin != destination &&
                (airport == origin || home)) {
            final adults = count('adults', 1);
            return LoungesPage(
                airport: airport,
                fromFlight: true,
                home: home,
                origin: origin,
                destination: destination,
                date: DateTime.tryParse(home ? back : q['depart'] ?? q['departure'] ?? ''),
                people: adults,
                travellers: adults + count('children', 0) + count('infants', 0),
            );
        }
        return LoungesPage(
            airport: airport,
            landing: q['way'] == 'in',
            people: math.min(maxLoungePeople, count('people', 1)),
        );
    }
}

/// A lounge and what the page prints for it; null when LoungePair gives no price.
typedef ShownLounge = ({Lounge lounge, num? amount});

enum LoungeSort { price, terminal }

/// "Terminal 2" before "Terminal 10", and both before the parts of an airport that are not
/// terminals (Singapore's Jewel).
int compareTerminals(String a, String b) {
    bool named(String s) => RegExp(r'^terminal\b', caseSensitive: false).hasMatch(s);
    if (named(a) != named(b)) return named(a) ? -1 : 1;
    int number(String s) => int.tryParse(RegExp(r'\d+').firstMatch(s)?.group(0) ?? '') ?? 0;
    final byNumber = number(a).compareTo(number(b));
    return byNumber != 0 ? byNumber : a.toLowerCase().compareTo(b.toLowerCase());
}

/// The airport's terminals as LoungePair names them, in order.
List<String> loungeTerminals(Iterable<ShownLounge> lounges) =>
    {for (final l in lounges) ?l.lounge.terminal}.toList()..sort(compareTerminals);

/// The kinds the airport has, lounges first.
List<LoungeKind> loungeKinds(Iterable<ShownLounge> lounges) =>
    LoungeKind.values.where((k) => lounges.any((l) => l.lounge.kind == k)).toList();

/// The price slider's two ends, in whole amounts. Null when every pass costs the same.
({double low, double high})? loungePriceScale(Iterable<ShownLounge> lounges) {
    final amounts = [for (final l in lounges) ?l.amount];
    if (amounts.isEmpty) return null;
    final low = amounts.reduce(math.min).ceilToDouble();
    final high = amounts.reduce(math.max).ceilToDouble();
    return high <= low ? null : (low: low, high: high);
}

/// The lounges the filters leave, in the order asked for. [lounges] come cheapest first.
List<ShownLounge> arrangeLounges(
    List<ShownLounge> lounges, {
    LoungeSort sort = LoungeSort.price,
    Set<LoungeKind> kinds = const {},
    Set<String> terminals = const {},
    num? upTo,
}) {
    final kept = [
        for (final l in lounges)
            if ((kinds.isEmpty || kinds.contains(l.lounge.kind)) &&
                (terminals.isEmpty || terminals.contains(l.lounge.terminal)) &&
                (upTo == null || (l.amount != null && l.amount! <= upTo)))
                l,
    ];
    if (sort == LoungeSort.price) return kept;
    // Terminal by terminal, each still cheapest first, and those with none named at the end.
    return [
        for (final terminal in loungeTerminals(kept)) ...kept.where((l) => l.lounge.terminal == terminal),
        ...kept.where((l) => l.lounge.terminal == null),
    ];
}
