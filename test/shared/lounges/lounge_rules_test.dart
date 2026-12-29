import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:cheapest_go_mobile/shared/lib/http.dart';
import 'package:cheapest_go_mobile/shared/lounges/lounge_rules.dart';
import 'package:cheapest_go_mobile/shared/lounges/lounges_api.dart';

import '../../features/lounges/lounge_fixtures.dart';

/// The rules app-v2 #175 and #182 show airport lounges by.
void main() {
  test('a terminal code is read out of what the airline says, and a name is not one', () {
    expect(['1', 'T3', 'Terminal 2E', ' t2 ', 'B'].map(terminalCode), ['1', '3', '2E', '2', 'B']);
    expect(['Main', 'Concourse A', '', null].map(terminalCode), everyElement(isNull));
    expect(isInTerminal('Terminal 1 - Concourse D', '1'), isTrue);
    expect(isInTerminal('Terminal 10', '1'), isFalse);
    expect(isInTerminal(null, '1'), isFalse);
  });

  test('a flight shows only the lounges in its own terminal', () {
    final found = terminalLounges([manila()], 'MNL', 'T1')!;
    expect(found.lounges.map((l) => l.id), ['b', 'd']);
    // Terminal 3 has a lounge and sleep pods: only the lounge is a lounge.
    expect(terminalLounges([manila()], 'MNL', '3')!.lounges.map((l) => l.id), ['a']);
    expect(terminalLounges([manila()], 'MNL', null), isNull);
    expect(terminalLounges([manila()], 'MNL', '2'), isNull);
    expect(terminalLounges([manila()], 'CRK', '1'), isNull);
  });

  test('which side of security, when LoungePair says', () {
    expect(securitySide('Airside (after security) · International'), SecuritySide.after);
    expect(securitySide('Landside'), SecuritySide.before);
    expect(securitySide('Level 3'), isNull);
  });

  test('a link leaves with the brand\'s tag, and only for LoungePair', () {
    expect(
      loungePairLink('https://www.loungepair.com/at/MNL/x/?ref=other').toString(),
      'https://www.loungepair.com/at/MNL/x/?ref=airango',
    );
    for (final bad in [
      'http://www.loungepair.com/at/MNL/',
      'https://loungepair.com.example.com/at/MNL/',
      'https://user@loungepair.com/at/MNL/',
      'https://loungepair.com/account',
      'javascript:alert(1)',
    ]) {
      expect(loungePairLink(bad), isNull, reason: bad);
    }
  });

  test('the airports asked about are the ones most flights leave from', () {
    expect(departureAirports(['NRT', 'HND', 'HND', '', 'A', 'B', 'C']), ['A', 'B', 'C', 'HND']);
  });

  test('a booked flight is still ahead until its own clock is well past', () {
    BookedDeparture at(DateTime t) => BookedDeparture(airport: 'MNL', destination: 'ICN', leavesAt: t);
    final now = DateTime.utc(2027, 1, 2, 12);
    expect(isStillAhead(at(DateTime(2027, 1, 2, 1)), now), isTrue);
    expect(isStillAhead(at(DateTime(2027, 1, 1, 23)), now), isFalse);
  });

  group('the page\'s address', () {
    test('a flight search that leaves from the airport', () {
      final out = LoungesPage.fromParams({
        'origin': 'Manila (MNL)', 'destination': 'Seoul (ICN)', 'depart': '2027-01-08',
        'return': '2027-01-12', 'adults': '2', 'children': '1', 'airport': 'MNL',
      });
      expect((out.fromFlight, out.home, out.people, out.travellers), (true, false, 2, 3));
      expect(out.asked.origin, 'MNL');
      final home = LoungesPage.fromParams({
        'origin': 'MNL', 'destination': 'ICN', 'depart': '2027-01-08', 'return': '2027-01-12', 'airport': 'ICN',
      });
      expect((home.fromFlight, home.home, home.date), (true, true, DateTime(2027, 1, 12)));
    });

    test('anything else is a search of its own', () {
      final p = LoungesPage.fromParams({'airport': 'icn', 'way': 'in', 'people': '40'});
      expect((p.airport, p.landing, p.people, p.fromFlight), ('ICN', true, 9, false));
      expect(LoungesPage.fromParams({}).airport, isNull);
      expect(LoungesPage.fromParams({'origin': 'MNL', 'destination': 'ICN', 'airport': 'NRT'}).fromFlight, isFalse);
    });
  });

  test('sorting and filters', () {
    final all = [for (final l in manila().lounges) (lounge: l, amount: l.price?.amount)];
    List<String> ids(List<ShownLounge> l) => l.map((e) => e.lounge.id).toList();
    expect(ids(arrangeLounges(all, sort: LoungeSort.terminal)), ['b', 'd', 'a', 'c']);
    expect(ids(arrangeLounges(all, kinds: {LoungeKind.sleep})), ['c']);
    expect(ids(arrangeLounges(all, terminals: {'Terminal 1'})), ['b', 'd']);
    expect(ids(arrangeLounges(all, upTo: 35)), ['a', 'b']);
    expect(loungePriceScale(all), (low: 25.0, high: 40.0));
    expect(loungePriceScale(all.take(1)), isNull);
    expect(['Jewel', 'Terminal 10', 'Terminal 2']..sort(compareTerminals), ['Terminal 2', 'Terminal 10', 'Jewel']);
  });

  group('asking', () {
    Map<String, dynamic>? sent;
    var calls = 0;
    var status = 200;
    var now = DateTime(2027);
    late LoungesApi api;

    setUp(() {
      calls = 0;
      status = 200;
      now = DateTime(2027);
      api = LoungesApi(
        now: () => now,
        client: HttpClientAdapter(client: MockClient((req) async {
          calls++;
          expect(req.url.path, '/api/v2/referrals/lounges');
          sent = jsonDecode(req.body) as Map<String, dynamic>;
          final group = {'airport': 'MNL', 'city': 'Manila', 'lounges': [loungeJson('a'), {'id': 'broken'}]};
          return http.Response(
            jsonEncode({'airports': [group, {'airport': 'CRK', 'lounges': <Object>[]}], 'arrivals': [group]}),
            status,
            headers: {'content-type': 'application/json'},
          );
        })),
      );
    });

    test('with the flight\'s two ends, and an answer kept four minutes', () async {
      const asked = LoungesAsked(['MNL'], origin: 'MNL', destination: 'ICN');
      final found = await api.at(asked);
      expect(found!.single.lounges.single.id, 'a');
      expect(sent, {'airports': ['MNL'], 'route': {'origin': 'MNL', 'destination': 'ICN'}});
      await api.at(asked);
      expect(calls, 1);
      now = now.add(const Duration(minutes: 4));
      await api.at(asked);
      expect(calls, 2);
    });

    test('just landed asks for arrivals', () async {
      expect(await api.at(const LoungesAsked(['MNL'], landing: true)), hasLength(1));
      expect(sent!['arrivals'], ['MNL']);
    });

    test('a failure is no lounges, never an error, and is not held on to', () async {
      status = 503;
      expect(await api.at(const LoungesAsked(['MNL'])), isNull);
      status = 200;
      expect(await api.at(const LoungesAsked(['MNL'])), hasLength(1));
    });
  });
}
